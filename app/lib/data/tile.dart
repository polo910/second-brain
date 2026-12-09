import '../theme/tokens.dart';

/// Tile model matching the tile contract (spec 4.2).
/// Parsing is strict for tile fields (bad data throws [FormatException]);
/// blocks of an unknown type or source kind are skipped so older apps
/// survive new blocks.

enum TileSize { small, medium, large }

enum TilePinned { none, top, bottom }

enum TileState { active, sleeping, archived }

enum TileAttention { calm, nudge, urgent }

enum BlockType {
  status('status'),
  nextUp('next_up'),
  progress('progress'),
  checklist('checklist'),
  chips('chips'),
  countdown('countdown'),
  chart('chart'),
  stat('stat'),
  slider('slider');

  const BlockType(this.json);
  final String json;

  static BlockType? tryParse(String value) {
    for (final t in values) {
      if (t.json == value) return t;
    }
    return null;
  }
}

enum SourceKind { today, items, routines, metric, events, pantry }

T _enum<T extends Enum>(List<T> values, Object? raw, String field) {
  for (final v in values) {
    if (v.name == raw) return v;
  }
  throw FormatException('Invalid $field: $raw');
}

T _req<T>(Map<String, dynamic> json, String field) {
  final v = json[field];
  if (v is! T) throw FormatException('Missing or invalid $field: $v');
  return v;
}

DateTime? _date(Object? raw) =>
    raw == null ? null : DateTime.parse(raw as String);

/// Where a computed block takes its data from (spec 4.2, "Źródła danych").
class Source {
  const Source({
    required this.kind,
    this.scope,
    this.itemKind,
    this.key,
    this.rangeDays,
    this.agg,
    this.bucket,
    this.limit,
    this.filter,
  });

  final SourceKind kind;

  /// items: today/tile/backlog; routines: today/tile/bare_minimum;
  /// events: tile/all.
  final String? scope;
  final String? itemKind;

  /// metric key, e.g. `squat_kg`.
  final String? key;
  final int? rangeDays;

  /// max / avg / sum / last.
  final String? agg;

  /// day / week.
  final String? bucket;
  final int? limit;

  /// pantry: all / running_out.
  final String? filter;

  factory Source.fromJson(Map<String, dynamic> json) => Source(
    kind: _enum(SourceKind.values, json['kind'], 'source.kind'),
    scope: json['scope'] as String?,
    itemKind: json['item_kind'] as String?,
    key: json['key'] as String?,
    rangeDays: json['range_days'] as int?,
    agg: json['agg'] as String?,
    bucket: json['bucket'] as String?,
    limit: json['limit'] as int?,
    filter: json['filter'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'scope': ?scope,
    'item_kind': ?itemKind,
    'key': ?key,
    'range_days': ?rangeDays,
    'agg': ?agg,
    'bucket': ?bucket,
    'limit': ?limit,
    'filter': ?filter,
  };
}

/// One block of a tile (spec 4.1). Only layout and data source, no values.
class Block {
  const Block({
    required this.type,
    this.variant,
    this.source,
    this.maxVisible,
    this.label,
    this.metricKey,
    this.min,
    this.max,
    this.step,
  });

  final BlockType type;

  /// progress: bar/drop; chart: line/week_bars; stat: number/streak.
  final String? variant;
  final Source? source;
  final int? maxVisible;
  final String? label;

  /// slider only.
  final String? metricKey;
  final num? min;
  final num? max;
  final num? step;

  /// Returns null for an unknown block type or source kind (a newer
  /// server may send blocks this app cannot compute).
  static Block? tryFromJson(Map<String, dynamic> json) {
    final type = BlockType.tryParse(_req<String>(json, 'type'));
    if (type == null) return null;
    final source = json['source'];
    if (source is Map &&
        !SourceKind.values.any((k) => k.name == source['kind'])) {
      return null;
    }
    return Block(
      type: type,
      variant: json['variant'] as String?,
      source: source == null
          ? null
          : Source.fromJson(source as Map<String, dynamic>),
      maxVisible: json['max_visible'] as int?,
      label: json['label'] as String?,
      metricKey: json['metric_key'] as String?,
      min: json['min'] as num?,
      max: json['max'] as num?,
      step: json['step'] as num?,
    );
  }

  Map<String, dynamic> toJson() => {
    'type': type.json,
    'variant': ?variant,
    'source': ?source?.toJson(),
    'max_visible': ?maxVisible,
    'label': ?label,
    'metric_key': ?metricKey,
    'min': ?min,
    'max': ?max,
    'step': ?step,
  };
}

/// AI suggestion shown by the `next_up` block.
class NextUp {
  const NextUp({
    required this.text,
    this.itemId,
    this.routineId,
    this.durationMin,
  });

  final String text;
  final String? itemId;
  final String? routineId;
  final int? durationMin;

  factory NextUp.fromJson(Map<String, dynamic> json) => NextUp(
    text: _req<String>(json, 'text'),
    itemId: json['item_id'] as String?,
    routineId: json['routine_id'] as String?,
    durationMin: json['duration_min'] as int?,
  );

  Map<String, dynamic> toJson() => {
    'text': text,
    'item_id': itemId,
    'routine_id': routineId,
    'duration_min': durationMin,
  };
}

class Tile {
  const Tile({
    required this.id,
    required this.userId,
    required this.key,
    required this.title,
    required this.icon,
    required this.tint,
    required this.size,
    required this.position,
    this.userPositioned = false,
    this.pinned = TilePinned.none,
    this.state = TileState.active,
    this.attention = TileAttention.calm,
    this.blocks = const [],
    this.statusText,
    this.statusValidUntil,
    this.nextUp,
    this.generatedAt,
  });

  final String id;
  final String userId;

  /// Stable snake_case category id, unique per user.
  final String key;
  final String title;

  /// Name from the closed icon list; unknown names fall back when drawn.
  final String icon;
  final TileTint tint;
  final TileSize size;
  final int position;
  final bool userPositioned;
  final TilePinned pinned;
  final TileState state;
  final TileAttention attention;
  final List<Block> blocks;
  final String? statusText;
  final DateTime? statusValidUntil;
  final NextUp? nextUp;
  final DateTime? generatedAt;

  Tile copyWith({
    String? title,
    TileTint? tint,
    TileSize? size,
    int? position,
    bool? userPositioned,
    TilePinned? pinned,
    TileState? state,
    TileAttention? attention,
  }) => Tile(
    id: id,
    userId: userId,
    key: key,
    title: title ?? this.title,
    icon: icon,
    tint: tint ?? this.tint,
    size: size ?? this.size,
    position: position ?? this.position,
    userPositioned: userPositioned ?? this.userPositioned,
    pinned: pinned ?? this.pinned,
    state: state ?? this.state,
    attention: attention ?? this.attention,
    blocks: blocks,
    statusText: statusText,
    statusValidUntil: statusValidUntil,
    nextUp: nextUp,
    generatedAt: generatedAt,
  );

  /// `status_text` and `next_up` are hidden after `status_valid_until`.
  bool aiTextVisibleAt(DateTime now) =>
      statusValidUntil == null || now.isBefore(statusValidUntil!);

  factory Tile.fromJson(Map<String, dynamic> json) {
    final rawBlocks = (json['blocks'] as List?) ?? const [];
    final nextUp = json['next_up'];
    return Tile(
      id: _req<String>(json, 'id'),
      userId: _req<String>(json, 'user_id'),
      key: _req<String>(json, 'key'),
      title: _req<String>(json, 'title'),
      icon: _req<String>(json, 'icon'),
      tint: _enum(TileTint.values, json['tint'], 'tint'),
      size: _enum(TileSize.values, json['size'], 'size'),
      position: _req<int>(json, 'position'),
      userPositioned: (json['user_positioned'] as bool?) ?? false,
      pinned: _enum(TilePinned.values, json['pinned'] ?? 'none', 'pinned'),
      state: _enum(TileState.values, json['state'] ?? 'active', 'state'),
      attention: _enum(
        TileAttention.values,
        json['attention'] ?? 'calm',
        'attention',
      ),
      blocks: [
        for (final b in rawBlocks)
          ?Block.tryFromJson(b as Map<String, dynamic>),
      ],
      statusText: json['status_text'] as String?,
      statusValidUntil: _date(json['status_valid_until']),
      nextUp: nextUp == null
          ? null
          : NextUp.fromJson(nextUp as Map<String, dynamic>),
      generatedAt: _date(json['generated_at']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    'key': key,
    'title': title,
    'icon': icon,
    'tint': tint.name,
    'size': size.name,
    'position': position,
    'user_positioned': userPositioned,
    'pinned': pinned.name,
    'state': state.name,
    'attention': attention.name,
    'blocks': [for (final b in blocks) b.toJson()],
    'status_text': statusText,
    'status_valid_until': statusValidUntil?.toUtc().toIso8601String(),
    'next_up': nextUp?.toJson(),
    'generated_at': generatedAt?.toUtc().toIso8601String(),
  };
}
