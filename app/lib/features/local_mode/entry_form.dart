import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../data/block_sources.dart';
import '../../data/local_db.dart';
import '../../data/tile.dart';
import '../../l10n/app_localizations.dart';
import '../../schedule/schedule.dart' show Freq, RRuleError, parseRRule;
import '../../theme/app_theme.dart';
import '../../theme/radii.dart';
import '../dashboard/dashboard_screen.dart';
import '../dashboard/grid_layout.dart' show orderTiles;
import '../tile_detail/tile_detail_sheet.dart' show undoDuration;
import 'manual_entry.dart';

String kindName(AppLocalizations l10n, EntryKind kind) => switch (kind) {
  EntryKind.task => l10n.kindTask,
  EntryKind.reminder => l10n.kindReminder,
  EntryKind.shopping => l10n.kindShopping,
  EntryKind.idea => l10n.kindIdea,
  EntryKind.event => l10n.kindEvent,
  EntryKind.routine => l10n.kindRoutine,
  EntryKind.product => l10n.kindProduct,
  EntryKind.measurement => l10n.kindMeasurement,
};

String _categoryName(AppLocalizations l10n, String id) => switch (id) {
  'dairy' => l10n.categoryDairy,
  'bread' => l10n.categoryBread,
  'produce' => l10n.categoryProduce,
  'meat' => l10n.categoryMeat,
  'dry' => l10n.categoryDry,
  _ => l10n.categoryOther,
};

/// A form sheet from the bottom, above the keyboard.
Future<T?> showFormSheet<T>(
  BuildContext context,
  Widget child,
) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: AppColors.of(context).surface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
  ),
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(child: child),
  ),
);

/// Adds an entry by hand and offers "Cofnij". [tile]: opened from its view
/// ([kind] fixed). [inbox]: an unsorted entry, the user says what it is.
Future<void> addEntry(
  BuildContext context, {
  EntryKind? kind,
  Tile? tile,
  Item? inbox,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final added = await showFormSheet<Added>(
    context,
    EntryForm(kind: kind, tile: tile, inbox: inbox),
  );
  if (added == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: undoDuration,
        content: Text(l10n.entryAdded(added.tileTitle)),
        action: SnackBarAction(label: l10n.undo, onPressed: added.undo),
      ),
    );
}

/// Edits an existing item, routine or event.
Future<void> editEntry(
  BuildContext context,
  WidgetRef ref,
  String table,
  String id,
) async {
  final db = ref.read(localDbProvider);
  if (db == null) return;
  final Object? row = switch (table) {
    'items' => await (db.select(
      db.items,
    )..where((r) => r.id.equals(id))).getSingleOrNull(),
    'routines' => await (db.select(
      db.routines,
    )..where((r) => r.id.equals(id))).getSingleOrNull(),
    'events' => await (db.select(
      db.events,
    )..where((r) => r.id.equals(id))).getSingleOrNull(),
    _ => null,
  };
  if (row == null || !context.mounted) return;
  await showFormSheet<Added>(context, EntryForm(editing: row));
}

enum _RepeatKind { days, every, week, other }

class EntryForm extends ConsumerStatefulWidget {
  const EntryForm({super.key, this.kind, this.tile, this.inbox, this.editing});

  /// Null: the user picks the kind (inbox).
  final EntryKind? kind;
  final Tile? tile;
  final Item? inbox;

  /// [Item], [Routine] or [Event].
  final Object? editing;

  @override
  ConsumerState<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends ConsumerState<EntryForm> {
  final _title = TextEditingController();
  final _details = TextEditingController();
  final _value = TextEditingController();
  final _quantity = TextEditingController();

  EntryKind _kind = EntryKind.task;
  String? _tileId;
  DateTime? _date;
  String? _time;
  bool _yearly = false;
  _RepeatKind _repeat = _RepeatKind.days;
  Set<int> _weekdays = {};
  int _every = 2;
  int _perWeek = 3;

  /// morning | afternoon | evening | hour (then [_time]).
  String _part = 'morning';
  bool _bare = false;
  String _category = 'other';
  bool _saving = false;

  DateTime get _today => userDay(ref.read(clockProvider)(), '04:00');

  @override
  void initState() {
    super.initState();
    _kind = widget.kind ?? EntryKind.task;
    _tileId = widget.tile?.id;
    if (widget.inbox case final inbox?) {
      _title.text = inbox.title;
      _details.text = inbox.details ?? '';
    }
    if (widget.tile?.key == 'today') _date = _today;
    if (widget.tile?.key == 'bare_minimum') _bare = true;
    if (_kind == EntryKind.measurement) _date = _today;
    switch (widget.editing) {
      case final Item i:
        _kind = switch (i.kind) {
          'shopping' => EntryKind.shopping,
          'idea' || 'note' => EntryKind.idea,
          _ => EntryKind.task,
        };
        _title.text = i.title;
        _details.text = i.details ?? '';
        _tileId = i.tileId;
        _date = i.dueDate == null ? null : parseDay(i.dueDate!);
        _time = _short(i.dueTime);
      case final Event e:
        _kind = EntryKind.event;
        _title.text = e.title;
        _tileId = e.tileId;
        _date = parseDay(e.date);
        _time = _short(e.time);
        _yearly = e.yearly;
      case final Routine r:
        _kind = EntryKind.routine;
        _title.text = r.title;
        _tileId = r.tileId;
        _bare = r.isBareMinimum;
        _readRepeat(r);
        final part = r.timeOfDay ?? 'morning';
        final isPart = const {'morning', 'afternoon', 'evening'}.contains(part);
        _part = isPart ? part : 'hour';
        _time = isPart ? null : _short(part);
    }
  }

  static String? _short(String? t) =>
      t == null || t.length < 5 ? null : t.substring(0, 5);

  /// The entry has a long text (from a long note in the inbox).
  bool get _hasDetails =>
      widget.inbox?.details != null ||
      switch (widget.editing) {
        final Item i => i.details != null,
        _ => false,
      };

  /// A longer name (a rename has no limit) must not be cut while editing.
  late final int _titleMax = math.max(80, _title.text.characters.length);

  void _readRepeat(Routine r) {
    switch (r.scheduleKind) {
      case 'interval':
        _repeat = _RepeatKind.every;
        _every = r.intervalDays ?? 1;
      case 'quota':
        _repeat = _RepeatKind.week;
        _perWeek = r.quotaCount ?? 1;
      default:
        _repeat = _RepeatKind.other;
        try {
          final rule = parseRRule(r.rrule ?? '');
          final simple = rule.interval == 1 && rule.byMonthDay.isEmpty;
          if (simple && rule.freq == Freq.daily ||
              simple && rule.freq == Freq.weekly && rule.byDay.isNotEmpty) {
            _repeat = _RepeatKind.days;
            _weekdays = {...rule.byDay};
          }
        } on RRuleError {
          // Kept as it is.
        }
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    _value.dispose();
    _quantity.dispose();
    super.dispose();
  }

  bool get _hasDate => const {
    EntryKind.task,
    EntryKind.reminder,
    EntryKind.event,
    EntryKind.measurement,
  }.contains(_kind);

  /// Event, reminder and measurement make no sense without a day.
  bool get _needsDate => _hasDate && _kind != EntryKind.task;

  double? get _number =>
      double.tryParse(_value.text.trim().replaceAll(',', '.'));

  bool get _valid =>
      !_saving &&
      (_kind == EntryKind.measurement
          ? _number != null && _number!.isFinite
          : _title.text.trim().isNotEmpty) &&
      (!_needsDate || _date != null) &&
      (_kind != EntryKind.reminder || _time != null && !_passed) &&
      (_kind != EntryKind.routine || _part != 'hour' || _time != null);

  /// The chosen moment is gone: a reminder for it would never come.
  bool get _passed {
    final date = _date, time = _time;
    if (_kind != EntryKind.reminder || date == null || time == null) {
      return false;
    }
    final t = time.split(':').map(int.parse).toList();
    return !DateTime(
      date.year,
      date.month,
      date.day,
      t[0],
      t[1],
    ).isAfter(ref.read(clockProvider)());
  }

  /// A past day only makes sense for something that comes back every year;
  /// a one-time event would be saved out of sight.
  bool get _pastEvent {
    final date = _date;
    return _kind == EntryKind.event && date != null && date.isBefore(_today);
  }

  EntryDraft _draft() => EntryDraft(
    kind: _kind,
    title: _title.text,
    details: _hasDetails ? _details.text : null,
    tileId: _selectedTile(_fitting()),
    date: _hasDate && _date != null ? isoDay(_date!) : null,
    time: _time,
    yearly: _yearly || _pastEvent,
    repeat: switch (_repeat) {
      _RepeatKind.days => OnDays(_weekdays),
      _RepeatKind.every => EveryDays(_every),
      _RepeatKind.week => TimesAWeek(_perWeek),
      _RepeatKind.other => null,
    },
    timeOfDay: _part == 'hour' ? _time : _part,
    bareMinimum: _bare,
    category: _category,
    quantity: _quantity.text.trim().isEmpty ? null : _quantity.text.trim(),
    value: _number,
  );

  Future<void> _save() async {
    if (!_valid) return;
    final entry = ref.read(manualEntryProvider);
    if (entry == null) return;
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final failed = AppLocalizations.of(context).localSaveFailed;
    setState(() => _saving = true);
    try {
      final (table, id) = switch (widget.editing) {
        final Item i => ('items', i.id),
        final Routine r => ('routines', r.id),
        final Event e => ('events', e.id),
        _ => ('', ''),
      };
      Added? added;
      if (table.isEmpty) {
        added = await entry.save(_draft(), inbox: widget.inbox);
      } else {
        await entry.update(table, id, _draft());
      }
      nav.pop(added);
    } on Object {
      if (mounted) setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  Future<void> _pickDate() async {
    final day = await showDatePicker(
      context: context,
      initialDate: _date ?? _today,
      firstDate: DateTime(_kind == EntryKind.event ? 1900 : _today.year - 5),
      lastDate: _kind == EntryKind.measurement
          ? _today
          : DateTime(_today.year + 10),
    );
    if (day != null && mounted) setState(() => _date = day);
  }

  Future<void> _pickTime() async {
    final t = (_time ?? '09:00').split(':').map(int.parse).toList();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: t[0], minute: t[1]),
    );
    if (picked == null || !mounted) return;
    setState(
      () => _time =
          '${picked.hour.toString().padLeft(2, '0')}:'
          '${picked.minute.toString().padLeft(2, '0')}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final editing = widget.editing != null;
    final choose = widget.kind == null && !editing;
    const gap = SizedBox(height: 12);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            choose ? l10n.inboxTitle : kindName(l10n, _kind),
            style: text.titleMedium,
          ),
          gap,
          if (choose) ...[
            Wrap(
              spacing: 8,
              children: [
                for (final k in EntryKind.values)
                  if (k != EntryKind.measurement)
                    ChoiceChip(
                      label: Text(kindName(l10n, k)),
                      selected: _kind == k,
                      onSelected: (_) => setState(() {
                        _kind = k;
                        _tileId = null;
                      }),
                    ),
              ],
            ),
            gap,
          ],
          if (_kind == EntryKind.measurement)
            TextField(
              key: const Key('entry-value'),
              controller: _value,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: InputDecoration(labelText: l10n.fieldValue),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _save(),
            )
          else
            TextField(
              key: const Key('entry-title'),
              controller: _title,
              autofocus: !editing && widget.inbox == null,
              maxLength: _titleMax,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.nameLabel,
                counterText: '',
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _save(),
            ),
          gap,
          if (_hasDetails && _kind.itemKind != null) ...[
            TextField(
              key: const Key('entry-details'),
              controller: _details,
              minLines: 2,
              maxLines: 8,
              decoration: InputDecoration(labelText: l10n.fieldDetails),
            ),
            gap,
          ] else if (_hasDetails) ...[
            Text(l10n.detailsStayInInbox, style: text.bodySmall),
            gap,
          ],
          if (_hasDate) ..._dateFields(l10n),
          if (_passed) ...[
            Text(l10n.reminderPassed, style: text.bodySmall),
            gap,
          ],
          if (_kind == EntryKind.event) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.fieldYearly, style: text.bodyMedium),
              value: _yearly || _pastEvent,
              onChanged: _pastEvent ? null : (v) => setState(() => _yearly = v),
            ),
            Text(l10n.eventRemindHint, style: text.bodySmall),
            gap,
          ],
          if (_kind == EntryKind.routine) ..._routineFields(l10n, text),
          if (_kind == EntryKind.product) ...[
            DropdownButtonFormField<String>(
              initialValue: _category,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.fieldCategory),
              items: [
                for (final c in shelfLifeDays.keys)
                  DropdownMenuItem(
                    value: c,
                    child: Text(_categoryName(l10n, c)),
                  ),
              ],
              onChanged: (c) => setState(() => _category = c ?? 'other'),
            ),
            TextField(
              controller: _quantity,
              maxLength: 30,
              decoration: InputDecoration(
                labelText: l10n.fieldQuantity,
                counterText: '',
              ),
            ),
            gap,
          ],
          _tileField(l10n),
          FilledButton(
            key: const Key('entry-save'),
            onPressed: _valid ? _save : null,
            child: Text(l10n.save),
          ),
        ],
      ),
    );
  }

  List<Widget> _dateFields(AppLocalizations l10n) {
    final date = _date;
    return [
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          _PickButton(
            label: date == null
                ? (_needsDate ? l10n.fieldPickDay : l10n.fieldNoDay)
                : l10n.fieldDay(DateFormat('d.MM.y', 'pl').format(date)),
            onPressed: _pickDate,
            onClear: date == null || _needsDate
                ? null
                : () => setState(() {
                    _date = null;
                    _time = null;
                  }),
          ),
          // An hour makes sense only with a day.
          if (_kind != EntryKind.measurement && (date != null || _needsDate))
            _timeButton(l10n, required: _kind == EntryKind.reminder),
        ],
      ),
      const SizedBox(height: 12),
    ];
  }

  Widget _timeButton(AppLocalizations l10n, {required bool required}) =>
      _PickButton(
        label: _time == null
            ? (required ? l10n.fieldPickHour : l10n.fieldNoHour)
            : l10n.fieldHour(_time!),
        onPressed: _pickTime,
        onClear: _time == null || required
            ? null
            : () => setState(() => _time = null),
      );

  List<Widget> _routineFields(AppLocalizations l10n, TextTheme text) => [
    Text(l10n.fieldRepeat, style: text.labelLarge),
    Wrap(
      spacing: 8,
      children: [
        for (final (kind, label) in [
          (_RepeatKind.days, l10n.repeatDays),
          (_RepeatKind.every, l10n.repeatEvery),
          (_RepeatKind.week, l10n.repeatWeek),
        ])
          ChoiceChip(
            label: Text(label),
            selected: _repeat == kind,
            onSelected: (_) => setState(() => _repeat = kind),
          ),
      ],
    ),
    switch (_repeat) {
      _RepeatKind.days => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            children: [
              for (var d = 1; d <= 7; d++)
                FilterChip(
                  // 1 January 2024 was a Monday.
                  label: Text(DateFormat.E('pl').format(DateTime(2024, 1, d))),
                  selected: _weekdays.contains(d),
                  onSelected: (on) => setState(
                    () => on ? _weekdays.add(d) : _weekdays.remove(d),
                  ),
                ),
            ],
          ),
          Text(l10n.repeatDaysHint, style: text.bodySmall),
        ],
      ),
      _RepeatKind.every => _Stepper(
        label: l10n.repeatEveryValue(_every),
        value: _every,
        max: 365,
        onChanged: (v) => setState(() => _every = v),
      ),
      _RepeatKind.week => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Stepper(
            label: l10n.repeatWeekValue(_perWeek),
            value: _perWeek,
            max: 7,
            onChanged: (v) => setState(() => _perWeek = v),
          ),
          Text(l10n.repeatWeekHint, style: text.bodySmall),
        ],
      ),
      _RepeatKind.other => Text(l10n.repeatOther, style: text.bodySmall),
    },
    const SizedBox(height: 12),
    Text(l10n.fieldPartOfDay, style: text.labelLarge),
    Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final (part, label) in [
          ('morning', l10n.partMorning),
          ('afternoon', l10n.partAfternoon),
          ('evening', l10n.partEvening),
          ('hour', l10n.partHour),
        ])
          ChoiceChip(
            label: Text(label),
            selected: _part == part,
            onSelected: (_) => setState(() => _part = part),
          ),
        if (_part == 'hour') _timeButton(l10n, required: true),
      ],
    ),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(l10n.fieldBareMinimum, style: text.bodyMedium),
      subtitle: Text(l10n.fieldBareMinimumHint, style: text.bodySmall),
      value: _bare,
      onChanged: (v) => setState(() => _bare = v),
    ),
    const SizedBox(height: 12),
  ];

  List<Tile> _fitting() => [
    for (final t in orderTiles(ref.read(dashboardTilesProvider)))
      if (tileLists(t, _kind)) t,
  ];

  /// Bare minimum routines may live only in the bare minimum tile.
  bool get _noTile => _kind == EntryKind.routine && _bare;

  String? _selectedTile(List<Tile> fitting) {
    if (_kind == EntryKind.measurement) return _tileId;
    if (fitting.any((t) => t.id == _tileId)) return _tileId;
    return _noTile ? null : fitting.firstOrNull?.id;
  }

  /// Which tile; hidden when there is no choice to make.
  Widget _tileField(AppLocalizations l10n) {
    if (_kind == EntryKind.measurement || _kind == EntryKind.product) {
      return const SizedBox.shrink();
    }
    final fitting = _fitting();
    final noTile = _noTile;
    final selected = _selectedTile(fitting);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<String?>(
        key: ValueKey(('entry-tile', _kind, selected, noTile)),
        initialValue: selected,
        isExpanded: true,
        decoration: InputDecoration(labelText: l10n.fieldTile),
        items: [
          if (noTile)
            DropdownMenuItem(child: Text(l10n.tileBareMinimum))
          else if (fitting.isEmpty)
            DropdownMenuItem(
              child: Text(
                l10n.fieldNewTile(templateName(l10n, _kind.template)),
              ),
            ),
          for (final t in fitting)
            DropdownMenuItem(
              value: t.id,
              child: Text(t.title, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (id) => setState(() => _tileId = id),
      ),
    );
  }
}

/// A date or time button with an optional "clear".
class _PickButton extends StatelessWidget {
  const _PickButton({
    required this.label,
    required this.onPressed,
    this.onClear,
  });
  final String label;
  final VoidCallback onPressed;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(
        child: OutlinedButton(onPressed: onPressed, child: Text(label)),
      ),
      if (onClear != null)
        IconButton(
          tooltip: AppLocalizations.of(context).fieldClear,
          icon: const Icon(Icons.close),
          onPressed: onClear,
        ),
    ],
  );
}

/// − value + between 1 and [max].
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
  });
  final String label;
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        IconButton(
          tooltip: l10n.fieldLess,
          icon: const Icon(Icons.remove),
          onPressed: value > 1 ? () => onChanged(value - 1) : null,
        ),
        Flexible(child: Text(label)),
        IconButton(
          tooltip: l10n.fieldMore,
          icon: const Icon(Icons.add),
          onPressed: value < max ? () => onChanged(value + 1) : null,
        ),
      ],
    );
  }
}
