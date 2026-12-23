// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'local_db.dart';

// ignore_for_file: type=lint
class $OutboxTable extends Outbox with TableInfo<$OutboxTable, OutboxEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _targetMeta = const VerificationMeta('target');
  @override
  late final GeneratedColumn<String> target = GeneratedColumn<String>(
    'table_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rowIdMeta = const VerificationMeta('rowId');
  @override
  late final GeneratedColumn<String> rowId = GeneratedColumn<String>(
    'row_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _opMeta = const VerificationMeta('op');
  @override
  late final GeneratedColumn<String> op = GeneratedColumn<String>(
    'op',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta(
    'attempts',
  );
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    target,
    rowId,
    op,
    payload,
    attempts,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'outbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<OutboxEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('table_name')) {
      context.handle(
        _targetMeta,
        target.isAcceptableOrUnknown(data['table_name']!, _targetMeta),
      );
    } else if (isInserting) {
      context.missing(_targetMeta);
    }
    if (data.containsKey('row_id')) {
      context.handle(
        _rowIdMeta,
        rowId.isAcceptableOrUnknown(data['row_id']!, _rowIdMeta),
      );
    } else if (isInserting) {
      context.missing(_rowIdMeta);
    }
    if (data.containsKey('op')) {
      context.handle(_opMeta, op.isAcceptableOrUnknown(data['op']!, _opMeta));
    } else if (isInserting) {
      context.missing(_opMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OutboxEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OutboxEntry(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      target: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}table_name'],
      )!,
      rowId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}row_id'],
      )!,
      op: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}op'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $OutboxTable createAlias(String alias) {
    return $OutboxTable(attachedDatabase, alias);
  }
}

class OutboxEntry extends DataClass implements Insertable<OutboxEntry> {
  final int id;
  final String target;
  final String rowId;
  final String op;
  final String payload;
  final int attempts;
  final DateTime createdAt;
  const OutboxEntry({
    required this.id,
    required this.target,
    required this.rowId,
    required this.op,
    required this.payload,
    required this.attempts,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['table_name'] = Variable<String>(target);
    map['row_id'] = Variable<String>(rowId);
    map['op'] = Variable<String>(op);
    map['payload'] = Variable<String>(payload);
    map['attempts'] = Variable<int>(attempts);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  OutboxCompanion toCompanion(bool nullToAbsent) {
    return OutboxCompanion(
      id: Value(id),
      target: Value(target),
      rowId: Value(rowId),
      op: Value(op),
      payload: Value(payload),
      attempts: Value(attempts),
      createdAt: Value(createdAt),
    );
  }

  factory OutboxEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OutboxEntry(
      id: serializer.fromJson<int>(json['id']),
      target: serializer.fromJson<String>(json['table_name']),
      rowId: serializer.fromJson<String>(json['row_id']),
      op: serializer.fromJson<String>(json['op']),
      payload: serializer.fromJson<String>(json['payload']),
      attempts: serializer.fromJson<int>(json['attempts']),
      createdAt: serializer.fromJson<DateTime>(json['created_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'table_name': serializer.toJson<String>(target),
      'row_id': serializer.toJson<String>(rowId),
      'op': serializer.toJson<String>(op),
      'payload': serializer.toJson<String>(payload),
      'attempts': serializer.toJson<int>(attempts),
      'created_at': serializer.toJson<DateTime>(createdAt),
    };
  }

  OutboxEntry copyWith({
    int? id,
    String? target,
    String? rowId,
    String? op,
    String? payload,
    int? attempts,
    DateTime? createdAt,
  }) => OutboxEntry(
    id: id ?? this.id,
    target: target ?? this.target,
    rowId: rowId ?? this.rowId,
    op: op ?? this.op,
    payload: payload ?? this.payload,
    attempts: attempts ?? this.attempts,
    createdAt: createdAt ?? this.createdAt,
  );
  OutboxEntry copyWithCompanion(OutboxCompanion data) {
    return OutboxEntry(
      id: data.id.present ? data.id.value : this.id,
      target: data.target.present ? data.target.value : this.target,
      rowId: data.rowId.present ? data.rowId.value : this.rowId,
      op: data.op.present ? data.op.value : this.op,
      payload: data.payload.present ? data.payload.value : this.payload,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OutboxEntry(')
          ..write('id: $id, ')
          ..write('target: $target, ')
          ..write('rowId: $rowId, ')
          ..write('op: $op, ')
          ..write('payload: $payload, ')
          ..write('attempts: $attempts, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, target, rowId, op, payload, attempts, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OutboxEntry &&
          other.id == this.id &&
          other.target == this.target &&
          other.rowId == this.rowId &&
          other.op == this.op &&
          other.payload == this.payload &&
          other.attempts == this.attempts &&
          other.createdAt == this.createdAt);
}

class OutboxCompanion extends UpdateCompanion<OutboxEntry> {
  final Value<int> id;
  final Value<String> target;
  final Value<String> rowId;
  final Value<String> op;
  final Value<String> payload;
  final Value<int> attempts;
  final Value<DateTime> createdAt;
  const OutboxCompanion({
    this.id = const Value.absent(),
    this.target = const Value.absent(),
    this.rowId = const Value.absent(),
    this.op = const Value.absent(),
    this.payload = const Value.absent(),
    this.attempts = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  OutboxCompanion.insert({
    this.id = const Value.absent(),
    required String target,
    required String rowId,
    required String op,
    required String payload,
    this.attempts = const Value.absent(),
    this.createdAt = const Value.absent(),
  }) : target = Value(target),
       rowId = Value(rowId),
       op = Value(op),
       payload = Value(payload);
  static Insertable<OutboxEntry> custom({
    Expression<int>? id,
    Expression<String>? target,
    Expression<String>? rowId,
    Expression<String>? op,
    Expression<String>? payload,
    Expression<int>? attempts,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (target != null) 'table_name': target,
      if (rowId != null) 'row_id': rowId,
      if (op != null) 'op': op,
      if (payload != null) 'payload': payload,
      if (attempts != null) 'attempts': attempts,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  OutboxCompanion copyWith({
    Value<int>? id,
    Value<String>? target,
    Value<String>? rowId,
    Value<String>? op,
    Value<String>? payload,
    Value<int>? attempts,
    Value<DateTime>? createdAt,
  }) {
    return OutboxCompanion(
      id: id ?? this.id,
      target: target ?? this.target,
      rowId: rowId ?? this.rowId,
      op: op ?? this.op,
      payload: payload ?? this.payload,
      attempts: attempts ?? this.attempts,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (target.present) {
      map['table_name'] = Variable<String>(target.value);
    }
    if (rowId.present) {
      map['row_id'] = Variable<String>(rowId.value);
    }
    if (op.present) {
      map['op'] = Variable<String>(op.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OutboxCompanion(')
          ..write('id: $id, ')
          ..write('target: $target, ')
          ..write('rowId: $rowId, ')
          ..write('op: $op, ')
          ..write('payload: $payload, ')
          ..write('attempts: $attempts, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $SyncCursorsTable extends SyncCursors
    with TableInfo<$SyncCursorsTable, SyncCursor> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncCursorsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _targetMeta = const VerificationMeta('target');
  @override
  late final GeneratedColumn<String> target = GeneratedColumn<String>(
    'table_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastChangeMeta = const VerificationMeta(
    'lastChange',
  );
  @override
  late final GeneratedColumn<String> lastChange = GeneratedColumn<String>(
    'last_change',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [target, lastChange];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_cursors';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncCursor> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('table_name')) {
      context.handle(
        _targetMeta,
        target.isAcceptableOrUnknown(data['table_name']!, _targetMeta),
      );
    } else if (isInserting) {
      context.missing(_targetMeta);
    }
    if (data.containsKey('last_change')) {
      context.handle(
        _lastChangeMeta,
        lastChange.isAcceptableOrUnknown(data['last_change']!, _lastChangeMeta),
      );
    } else if (isInserting) {
      context.missing(_lastChangeMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {target};
  @override
  SyncCursor map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncCursor(
      target: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}table_name'],
      )!,
      lastChange: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_change'],
      )!,
    );
  }

  @override
  $SyncCursorsTable createAlias(String alias) {
    return $SyncCursorsTable(attachedDatabase, alias);
  }
}

class SyncCursor extends DataClass implements Insertable<SyncCursor> {
  final String target;
  final String lastChange;
  const SyncCursor({required this.target, required this.lastChange});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['table_name'] = Variable<String>(target);
    map['last_change'] = Variable<String>(lastChange);
    return map;
  }

  SyncCursorsCompanion toCompanion(bool nullToAbsent) {
    return SyncCursorsCompanion(
      target: Value(target),
      lastChange: Value(lastChange),
    );
  }

  factory SyncCursor.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncCursor(
      target: serializer.fromJson<String>(json['table_name']),
      lastChange: serializer.fromJson<String>(json['last_change']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'table_name': serializer.toJson<String>(target),
      'last_change': serializer.toJson<String>(lastChange),
    };
  }

  SyncCursor copyWith({String? target, String? lastChange}) => SyncCursor(
    target: target ?? this.target,
    lastChange: lastChange ?? this.lastChange,
  );
  SyncCursor copyWithCompanion(SyncCursorsCompanion data) {
    return SyncCursor(
      target: data.target.present ? data.target.value : this.target,
      lastChange: data.lastChange.present
          ? data.lastChange.value
          : this.lastChange,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncCursor(')
          ..write('target: $target, ')
          ..write('lastChange: $lastChange')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(target, lastChange);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncCursor &&
          other.target == this.target &&
          other.lastChange == this.lastChange);
}

class SyncCursorsCompanion extends UpdateCompanion<SyncCursor> {
  final Value<String> target;
  final Value<String> lastChange;
  final Value<int> rowid;
  const SyncCursorsCompanion({
    this.target = const Value.absent(),
    this.lastChange = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncCursorsCompanion.insert({
    required String target,
    required String lastChange,
    this.rowid = const Value.absent(),
  }) : target = Value(target),
       lastChange = Value(lastChange);
  static Insertable<SyncCursor> custom({
    Expression<String>? target,
    Expression<String>? lastChange,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (target != null) 'table_name': target,
      if (lastChange != null) 'last_change': lastChange,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncCursorsCompanion copyWith({
    Value<String>? target,
    Value<String>? lastChange,
    Value<int>? rowid,
  }) {
    return SyncCursorsCompanion(
      target: target ?? this.target,
      lastChange: lastChange ?? this.lastChange,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (target.present) {
      map['table_name'] = Variable<String>(target.value);
    }
    if (lastChange.present) {
      map['last_change'] = Variable<String>(lastChange.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncCursorsCompanion(')
          ..write('target: $target, ')
          ..write('lastChange: $lastChange, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ProfilesTable extends Profiles with TableInfo<$ProfilesTable, Profile> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProfilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _displayNameMeta = const VerificationMeta(
    'displayName',
  );
  @override
  late final GeneratedColumn<String> displayName = GeneratedColumn<String>(
    'display_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _localeMeta = const VerificationMeta('locale');
  @override
  late final GeneratedColumn<String> locale = GeneratedColumn<String>(
    'locale',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pl'),
  );
  static const VerificationMeta _timezoneMeta = const VerificationMeta(
    'timezone',
  );
  @override
  late final GeneratedColumn<String> timezone = GeneratedColumn<String>(
    'timezone',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('Europe/Warsaw'),
  );
  static const VerificationMeta _themeMeta = const VerificationMeta('theme');
  @override
  late final GeneratedColumn<String> theme = GeneratedColumn<String>(
    'theme',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('powder'),
  );
  static const VerificationMeta _dayRolloverMeta = const VerificationMeta(
    'dayRollover',
  );
  @override
  late final GeneratedColumn<String> dayRollover = GeneratedColumn<String>(
    'day_rollover',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('04:00'),
  );
  static const VerificationMeta _dayStartMeta = const VerificationMeta(
    'dayStart',
  );
  @override
  late final GeneratedColumn<String> dayStart = GeneratedColumn<String>(
    'day_start',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('08:00'),
  );
  static const VerificationMeta _eveningStartMeta = const VerificationMeta(
    'eveningStart',
  );
  @override
  late final GeneratedColumn<String> eveningStart = GeneratedColumn<String>(
    'evening_start',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('19:30'),
  );
  static const VerificationMeta _eveningDigestAtMeta = const VerificationMeta(
    'eveningDigestAt',
  );
  @override
  late final GeneratedColumn<String> eveningDigestAt = GeneratedColumn<String>(
    'evening_digest_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('21:00'),
  );
  static const VerificationMeta _quietFromMeta = const VerificationMeta(
    'quietFrom',
  );
  @override
  late final GeneratedColumn<String> quietFrom = GeneratedColumn<String>(
    'quiet_from',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('22:30'),
  );
  static const VerificationMeta _quietToMeta = const VerificationMeta(
    'quietTo',
  );
  @override
  late final GeneratedColumn<String> quietTo = GeneratedColumn<String>(
    'quiet_to',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('07:30'),
  );
  static const VerificationMeta _mainBlockMeta = const VerificationMeta(
    'mainBlock',
  );
  @override
  late final GeneratedColumn<String> mainBlock = GeneratedColumn<String>(
    'main_block',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reduceMotionMeta = const VerificationMeta(
    'reduceMotion',
  );
  @override
  late final GeneratedColumn<bool> reduceMotion = GeneratedColumn<bool>(
    'reduce_motion',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("reduce_motion" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _settingsMeta = const VerificationMeta(
    'settings',
  );
  @override
  late final GeneratedColumn<String> settings = GeneratedColumn<String>(
    'settings',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _aiConsentAtMeta = const VerificationMeta(
    'aiConsentAt',
  );
  @override
  late final GeneratedColumn<DateTime> aiConsentAt = GeneratedColumn<DateTime>(
    'ai_consent_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _aiConsentVersionMeta = const VerificationMeta(
    'aiConsentVersion',
  );
  @override
  late final GeneratedColumn<String> aiConsentVersion = GeneratedColumn<String>(
    'ai_consent_version',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _onboardedAtMeta = const VerificationMeta(
    'onboardedAt',
  );
  @override
  late final GeneratedColumn<DateTime> onboardedAt = GeneratedColumn<DateTime>(
    'onboarded_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastSeenAtMeta = const VerificationMeta(
    'lastSeenAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastSeenAt = GeneratedColumn<DateTime>(
    'last_seen_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nextRefreshAtMeta = const VerificationMeta(
    'nextRefreshAt',
  );
  @override
  late final GeneratedColumn<DateTime> nextRefreshAt =
      GeneratedColumn<DateTime>(
        'next_refresh_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    displayName,
    locale,
    timezone,
    theme,
    dayRollover,
    dayStart,
    eveningStart,
    eveningDigestAt,
    quietFrom,
    quietTo,
    mainBlock,
    reduceMotion,
    settings,
    aiConsentAt,
    aiConsentVersion,
    onboardedAt,
    lastSeenAt,
    nextRefreshAt,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<Profile> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('display_name')) {
      context.handle(
        _displayNameMeta,
        displayName.isAcceptableOrUnknown(
          data['display_name']!,
          _displayNameMeta,
        ),
      );
    }
    if (data.containsKey('locale')) {
      context.handle(
        _localeMeta,
        locale.isAcceptableOrUnknown(data['locale']!, _localeMeta),
      );
    }
    if (data.containsKey('timezone')) {
      context.handle(
        _timezoneMeta,
        timezone.isAcceptableOrUnknown(data['timezone']!, _timezoneMeta),
      );
    }
    if (data.containsKey('theme')) {
      context.handle(
        _themeMeta,
        theme.isAcceptableOrUnknown(data['theme']!, _themeMeta),
      );
    }
    if (data.containsKey('day_rollover')) {
      context.handle(
        _dayRolloverMeta,
        dayRollover.isAcceptableOrUnknown(
          data['day_rollover']!,
          _dayRolloverMeta,
        ),
      );
    }
    if (data.containsKey('day_start')) {
      context.handle(
        _dayStartMeta,
        dayStart.isAcceptableOrUnknown(data['day_start']!, _dayStartMeta),
      );
    }
    if (data.containsKey('evening_start')) {
      context.handle(
        _eveningStartMeta,
        eveningStart.isAcceptableOrUnknown(
          data['evening_start']!,
          _eveningStartMeta,
        ),
      );
    }
    if (data.containsKey('evening_digest_at')) {
      context.handle(
        _eveningDigestAtMeta,
        eveningDigestAt.isAcceptableOrUnknown(
          data['evening_digest_at']!,
          _eveningDigestAtMeta,
        ),
      );
    }
    if (data.containsKey('quiet_from')) {
      context.handle(
        _quietFromMeta,
        quietFrom.isAcceptableOrUnknown(data['quiet_from']!, _quietFromMeta),
      );
    }
    if (data.containsKey('quiet_to')) {
      context.handle(
        _quietToMeta,
        quietTo.isAcceptableOrUnknown(data['quiet_to']!, _quietToMeta),
      );
    }
    if (data.containsKey('main_block')) {
      context.handle(
        _mainBlockMeta,
        mainBlock.isAcceptableOrUnknown(data['main_block']!, _mainBlockMeta),
      );
    }
    if (data.containsKey('reduce_motion')) {
      context.handle(
        _reduceMotionMeta,
        reduceMotion.isAcceptableOrUnknown(
          data['reduce_motion']!,
          _reduceMotionMeta,
        ),
      );
    }
    if (data.containsKey('settings')) {
      context.handle(
        _settingsMeta,
        settings.isAcceptableOrUnknown(data['settings']!, _settingsMeta),
      );
    }
    if (data.containsKey('ai_consent_at')) {
      context.handle(
        _aiConsentAtMeta,
        aiConsentAt.isAcceptableOrUnknown(
          data['ai_consent_at']!,
          _aiConsentAtMeta,
        ),
      );
    }
    if (data.containsKey('ai_consent_version')) {
      context.handle(
        _aiConsentVersionMeta,
        aiConsentVersion.isAcceptableOrUnknown(
          data['ai_consent_version']!,
          _aiConsentVersionMeta,
        ),
      );
    }
    if (data.containsKey('onboarded_at')) {
      context.handle(
        _onboardedAtMeta,
        onboardedAt.isAcceptableOrUnknown(
          data['onboarded_at']!,
          _onboardedAtMeta,
        ),
      );
    }
    if (data.containsKey('last_seen_at')) {
      context.handle(
        _lastSeenAtMeta,
        lastSeenAt.isAcceptableOrUnknown(
          data['last_seen_at']!,
          _lastSeenAtMeta,
        ),
      );
    }
    if (data.containsKey('next_refresh_at')) {
      context.handle(
        _nextRefreshAtMeta,
        nextRefreshAt.isAcceptableOrUnknown(
          data['next_refresh_at']!,
          _nextRefreshAtMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Profile map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Profile(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      displayName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_name'],
      ),
      locale: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}locale'],
      )!,
      timezone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}timezone'],
      )!,
      theme: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}theme'],
      )!,
      dayRollover: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}day_rollover'],
      )!,
      dayStart: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}day_start'],
      )!,
      eveningStart: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}evening_start'],
      )!,
      eveningDigestAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}evening_digest_at'],
      )!,
      quietFrom: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quiet_from'],
      )!,
      quietTo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quiet_to'],
      )!,
      mainBlock: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}main_block'],
      ),
      reduceMotion: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}reduce_motion'],
      )!,
      settings: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}settings'],
      )!,
      aiConsentAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ai_consent_at'],
      ),
      aiConsentVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ai_consent_version'],
      ),
      onboardedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}onboarded_at'],
      ),
      lastSeenAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_seen_at'],
      ),
      nextRefreshAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}next_refresh_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ProfilesTable createAlias(String alias) {
    return $ProfilesTable(attachedDatabase, alias);
  }
}

class Profile extends DataClass implements Insertable<Profile> {
  final String id;
  final String? displayName;
  final String locale;
  final String timezone;
  final String theme;
  final String dayRollover;
  final String dayStart;
  final String eveningStart;
  final String eveningDigestAt;
  final String quietFrom;
  final String quietTo;
  final String? mainBlock;
  final bool reduceMotion;
  final String settings;
  final DateTime? aiConsentAt;
  final String? aiConsentVersion;
  final DateTime? onboardedAt;
  final DateTime? lastSeenAt;
  final DateTime? nextRefreshAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  const Profile({
    required this.id,
    this.displayName,
    required this.locale,
    required this.timezone,
    required this.theme,
    required this.dayRollover,
    required this.dayStart,
    required this.eveningStart,
    required this.eveningDigestAt,
    required this.quietFrom,
    required this.quietTo,
    this.mainBlock,
    required this.reduceMotion,
    required this.settings,
    this.aiConsentAt,
    this.aiConsentVersion,
    this.onboardedAt,
    this.lastSeenAt,
    this.nextRefreshAt,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || displayName != null) {
      map['display_name'] = Variable<String>(displayName);
    }
    map['locale'] = Variable<String>(locale);
    map['timezone'] = Variable<String>(timezone);
    map['theme'] = Variable<String>(theme);
    map['day_rollover'] = Variable<String>(dayRollover);
    map['day_start'] = Variable<String>(dayStart);
    map['evening_start'] = Variable<String>(eveningStart);
    map['evening_digest_at'] = Variable<String>(eveningDigestAt);
    map['quiet_from'] = Variable<String>(quietFrom);
    map['quiet_to'] = Variable<String>(quietTo);
    if (!nullToAbsent || mainBlock != null) {
      map['main_block'] = Variable<String>(mainBlock);
    }
    map['reduce_motion'] = Variable<bool>(reduceMotion);
    map['settings'] = Variable<String>(settings);
    if (!nullToAbsent || aiConsentAt != null) {
      map['ai_consent_at'] = Variable<DateTime>(aiConsentAt);
    }
    if (!nullToAbsent || aiConsentVersion != null) {
      map['ai_consent_version'] = Variable<String>(aiConsentVersion);
    }
    if (!nullToAbsent || onboardedAt != null) {
      map['onboarded_at'] = Variable<DateTime>(onboardedAt);
    }
    if (!nullToAbsent || lastSeenAt != null) {
      map['last_seen_at'] = Variable<DateTime>(lastSeenAt);
    }
    if (!nullToAbsent || nextRefreshAt != null) {
      map['next_refresh_at'] = Variable<DateTime>(nextRefreshAt);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  ProfilesCompanion toCompanion(bool nullToAbsent) {
    return ProfilesCompanion(
      id: Value(id),
      displayName: displayName == null && nullToAbsent
          ? const Value.absent()
          : Value(displayName),
      locale: Value(locale),
      timezone: Value(timezone),
      theme: Value(theme),
      dayRollover: Value(dayRollover),
      dayStart: Value(dayStart),
      eveningStart: Value(eveningStart),
      eveningDigestAt: Value(eveningDigestAt),
      quietFrom: Value(quietFrom),
      quietTo: Value(quietTo),
      mainBlock: mainBlock == null && nullToAbsent
          ? const Value.absent()
          : Value(mainBlock),
      reduceMotion: Value(reduceMotion),
      settings: Value(settings),
      aiConsentAt: aiConsentAt == null && nullToAbsent
          ? const Value.absent()
          : Value(aiConsentAt),
      aiConsentVersion: aiConsentVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(aiConsentVersion),
      onboardedAt: onboardedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(onboardedAt),
      lastSeenAt: lastSeenAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSeenAt),
      nextRefreshAt: nextRefreshAt == null && nullToAbsent
          ? const Value.absent()
          : Value(nextRefreshAt),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory Profile.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Profile(
      id: serializer.fromJson<String>(json['id']),
      displayName: serializer.fromJson<String?>(json['display_name']),
      locale: serializer.fromJson<String>(json['locale']),
      timezone: serializer.fromJson<String>(json['timezone']),
      theme: serializer.fromJson<String>(json['theme']),
      dayRollover: serializer.fromJson<String>(json['day_rollover']),
      dayStart: serializer.fromJson<String>(json['day_start']),
      eveningStart: serializer.fromJson<String>(json['evening_start']),
      eveningDigestAt: serializer.fromJson<String>(json['evening_digest_at']),
      quietFrom: serializer.fromJson<String>(json['quiet_from']),
      quietTo: serializer.fromJson<String>(json['quiet_to']),
      mainBlock: serializer.fromJson<String?>(json['main_block']),
      reduceMotion: serializer.fromJson<bool>(json['reduce_motion']),
      settings: serializer.fromJson<String>(json['settings']),
      aiConsentAt: serializer.fromJson<DateTime?>(json['ai_consent_at']),
      aiConsentVersion: serializer.fromJson<String?>(
        json['ai_consent_version'],
      ),
      onboardedAt: serializer.fromJson<DateTime?>(json['onboarded_at']),
      lastSeenAt: serializer.fromJson<DateTime?>(json['last_seen_at']),
      nextRefreshAt: serializer.fromJson<DateTime?>(json['next_refresh_at']),
      createdAt: serializer.fromJson<DateTime>(json['created_at']),
      updatedAt: serializer.fromJson<DateTime>(json['updated_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'display_name': serializer.toJson<String?>(displayName),
      'locale': serializer.toJson<String>(locale),
      'timezone': serializer.toJson<String>(timezone),
      'theme': serializer.toJson<String>(theme),
      'day_rollover': serializer.toJson<String>(dayRollover),
      'day_start': serializer.toJson<String>(dayStart),
      'evening_start': serializer.toJson<String>(eveningStart),
      'evening_digest_at': serializer.toJson<String>(eveningDigestAt),
      'quiet_from': serializer.toJson<String>(quietFrom),
      'quiet_to': serializer.toJson<String>(quietTo),
      'main_block': serializer.toJson<String?>(mainBlock),
      'reduce_motion': serializer.toJson<bool>(reduceMotion),
      'settings': serializer.toJson<String>(settings),
      'ai_consent_at': serializer.toJson<DateTime?>(aiConsentAt),
      'ai_consent_version': serializer.toJson<String?>(aiConsentVersion),
      'onboarded_at': serializer.toJson<DateTime?>(onboardedAt),
      'last_seen_at': serializer.toJson<DateTime?>(lastSeenAt),
      'next_refresh_at': serializer.toJson<DateTime?>(nextRefreshAt),
      'created_at': serializer.toJson<DateTime>(createdAt),
      'updated_at': serializer.toJson<DateTime>(updatedAt),
    };
  }

  Profile copyWith({
    String? id,
    Value<String?> displayName = const Value.absent(),
    String? locale,
    String? timezone,
    String? theme,
    String? dayRollover,
    String? dayStart,
    String? eveningStart,
    String? eveningDigestAt,
    String? quietFrom,
    String? quietTo,
    Value<String?> mainBlock = const Value.absent(),
    bool? reduceMotion,
    String? settings,
    Value<DateTime?> aiConsentAt = const Value.absent(),
    Value<String?> aiConsentVersion = const Value.absent(),
    Value<DateTime?> onboardedAt = const Value.absent(),
    Value<DateTime?> lastSeenAt = const Value.absent(),
    Value<DateTime?> nextRefreshAt = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => Profile(
    id: id ?? this.id,
    displayName: displayName.present ? displayName.value : this.displayName,
    locale: locale ?? this.locale,
    timezone: timezone ?? this.timezone,
    theme: theme ?? this.theme,
    dayRollover: dayRollover ?? this.dayRollover,
    dayStart: dayStart ?? this.dayStart,
    eveningStart: eveningStart ?? this.eveningStart,
    eveningDigestAt: eveningDigestAt ?? this.eveningDigestAt,
    quietFrom: quietFrom ?? this.quietFrom,
    quietTo: quietTo ?? this.quietTo,
    mainBlock: mainBlock.present ? mainBlock.value : this.mainBlock,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    settings: settings ?? this.settings,
    aiConsentAt: aiConsentAt.present ? aiConsentAt.value : this.aiConsentAt,
    aiConsentVersion: aiConsentVersion.present
        ? aiConsentVersion.value
        : this.aiConsentVersion,
    onboardedAt: onboardedAt.present ? onboardedAt.value : this.onboardedAt,
    lastSeenAt: lastSeenAt.present ? lastSeenAt.value : this.lastSeenAt,
    nextRefreshAt: nextRefreshAt.present
        ? nextRefreshAt.value
        : this.nextRefreshAt,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Profile copyWithCompanion(ProfilesCompanion data) {
    return Profile(
      id: data.id.present ? data.id.value : this.id,
      displayName: data.displayName.present
          ? data.displayName.value
          : this.displayName,
      locale: data.locale.present ? data.locale.value : this.locale,
      timezone: data.timezone.present ? data.timezone.value : this.timezone,
      theme: data.theme.present ? data.theme.value : this.theme,
      dayRollover: data.dayRollover.present
          ? data.dayRollover.value
          : this.dayRollover,
      dayStart: data.dayStart.present ? data.dayStart.value : this.dayStart,
      eveningStart: data.eveningStart.present
          ? data.eveningStart.value
          : this.eveningStart,
      eveningDigestAt: data.eveningDigestAt.present
          ? data.eveningDigestAt.value
          : this.eveningDigestAt,
      quietFrom: data.quietFrom.present ? data.quietFrom.value : this.quietFrom,
      quietTo: data.quietTo.present ? data.quietTo.value : this.quietTo,
      mainBlock: data.mainBlock.present ? data.mainBlock.value : this.mainBlock,
      reduceMotion: data.reduceMotion.present
          ? data.reduceMotion.value
          : this.reduceMotion,
      settings: data.settings.present ? data.settings.value : this.settings,
      aiConsentAt: data.aiConsentAt.present
          ? data.aiConsentAt.value
          : this.aiConsentAt,
      aiConsentVersion: data.aiConsentVersion.present
          ? data.aiConsentVersion.value
          : this.aiConsentVersion,
      onboardedAt: data.onboardedAt.present
          ? data.onboardedAt.value
          : this.onboardedAt,
      lastSeenAt: data.lastSeenAt.present
          ? data.lastSeenAt.value
          : this.lastSeenAt,
      nextRefreshAt: data.nextRefreshAt.present
          ? data.nextRefreshAt.value
          : this.nextRefreshAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Profile(')
          ..write('id: $id, ')
          ..write('displayName: $displayName, ')
          ..write('locale: $locale, ')
          ..write('timezone: $timezone, ')
          ..write('theme: $theme, ')
          ..write('dayRollover: $dayRollover, ')
          ..write('dayStart: $dayStart, ')
          ..write('eveningStart: $eveningStart, ')
          ..write('eveningDigestAt: $eveningDigestAt, ')
          ..write('quietFrom: $quietFrom, ')
          ..write('quietTo: $quietTo, ')
          ..write('mainBlock: $mainBlock, ')
          ..write('reduceMotion: $reduceMotion, ')
          ..write('settings: $settings, ')
          ..write('aiConsentAt: $aiConsentAt, ')
          ..write('aiConsentVersion: $aiConsentVersion, ')
          ..write('onboardedAt: $onboardedAt, ')
          ..write('lastSeenAt: $lastSeenAt, ')
          ..write('nextRefreshAt: $nextRefreshAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    displayName,
    locale,
    timezone,
    theme,
    dayRollover,
    dayStart,
    eveningStart,
    eveningDigestAt,
    quietFrom,
    quietTo,
    mainBlock,
    reduceMotion,
    settings,
    aiConsentAt,
    aiConsentVersion,
    onboardedAt,
    lastSeenAt,
    nextRefreshAt,
    createdAt,
    updatedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Profile &&
          other.id == this.id &&
          other.displayName == this.displayName &&
          other.locale == this.locale &&
          other.timezone == this.timezone &&
          other.theme == this.theme &&
          other.dayRollover == this.dayRollover &&
          other.dayStart == this.dayStart &&
          other.eveningStart == this.eveningStart &&
          other.eveningDigestAt == this.eveningDigestAt &&
          other.quietFrom == this.quietFrom &&
          other.quietTo == this.quietTo &&
          other.mainBlock == this.mainBlock &&
          other.reduceMotion == this.reduceMotion &&
          other.settings == this.settings &&
          other.aiConsentAt == this.aiConsentAt &&
          other.aiConsentVersion == this.aiConsentVersion &&
          other.onboardedAt == this.onboardedAt &&
          other.lastSeenAt == this.lastSeenAt &&
          other.nextRefreshAt == this.nextRefreshAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class ProfilesCompanion extends UpdateCompanion<Profile> {
  final Value<String> id;
  final Value<String?> displayName;
  final Value<String> locale;
  final Value<String> timezone;
  final Value<String> theme;
  final Value<String> dayRollover;
  final Value<String> dayStart;
  final Value<String> eveningStart;
  final Value<String> eveningDigestAt;
  final Value<String> quietFrom;
  final Value<String> quietTo;
  final Value<String?> mainBlock;
  final Value<bool> reduceMotion;
  final Value<String> settings;
  final Value<DateTime?> aiConsentAt;
  final Value<String?> aiConsentVersion;
  final Value<DateTime?> onboardedAt;
  final Value<DateTime?> lastSeenAt;
  final Value<DateTime?> nextRefreshAt;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const ProfilesCompanion({
    this.id = const Value.absent(),
    this.displayName = const Value.absent(),
    this.locale = const Value.absent(),
    this.timezone = const Value.absent(),
    this.theme = const Value.absent(),
    this.dayRollover = const Value.absent(),
    this.dayStart = const Value.absent(),
    this.eveningStart = const Value.absent(),
    this.eveningDigestAt = const Value.absent(),
    this.quietFrom = const Value.absent(),
    this.quietTo = const Value.absent(),
    this.mainBlock = const Value.absent(),
    this.reduceMotion = const Value.absent(),
    this.settings = const Value.absent(),
    this.aiConsentAt = const Value.absent(),
    this.aiConsentVersion = const Value.absent(),
    this.onboardedAt = const Value.absent(),
    this.lastSeenAt = const Value.absent(),
    this.nextRefreshAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProfilesCompanion.insert({
    required String id,
    this.displayName = const Value.absent(),
    this.locale = const Value.absent(),
    this.timezone = const Value.absent(),
    this.theme = const Value.absent(),
    this.dayRollover = const Value.absent(),
    this.dayStart = const Value.absent(),
    this.eveningStart = const Value.absent(),
    this.eveningDigestAt = const Value.absent(),
    this.quietFrom = const Value.absent(),
    this.quietTo = const Value.absent(),
    this.mainBlock = const Value.absent(),
    this.reduceMotion = const Value.absent(),
    this.settings = const Value.absent(),
    this.aiConsentAt = const Value.absent(),
    this.aiConsentVersion = const Value.absent(),
    this.onboardedAt = const Value.absent(),
    this.lastSeenAt = const Value.absent(),
    this.nextRefreshAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id);
  static Insertable<Profile> custom({
    Expression<String>? id,
    Expression<String>? displayName,
    Expression<String>? locale,
    Expression<String>? timezone,
    Expression<String>? theme,
    Expression<String>? dayRollover,
    Expression<String>? dayStart,
    Expression<String>? eveningStart,
    Expression<String>? eveningDigestAt,
    Expression<String>? quietFrom,
    Expression<String>? quietTo,
    Expression<String>? mainBlock,
    Expression<bool>? reduceMotion,
    Expression<String>? settings,
    Expression<DateTime>? aiConsentAt,
    Expression<String>? aiConsentVersion,
    Expression<DateTime>? onboardedAt,
    Expression<DateTime>? lastSeenAt,
    Expression<DateTime>? nextRefreshAt,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (displayName != null) 'display_name': displayName,
      if (locale != null) 'locale': locale,
      if (timezone != null) 'timezone': timezone,
      if (theme != null) 'theme': theme,
      if (dayRollover != null) 'day_rollover': dayRollover,
      if (dayStart != null) 'day_start': dayStart,
      if (eveningStart != null) 'evening_start': eveningStart,
      if (eveningDigestAt != null) 'evening_digest_at': eveningDigestAt,
      if (quietFrom != null) 'quiet_from': quietFrom,
      if (quietTo != null) 'quiet_to': quietTo,
      if (mainBlock != null) 'main_block': mainBlock,
      if (reduceMotion != null) 'reduce_motion': reduceMotion,
      if (settings != null) 'settings': settings,
      if (aiConsentAt != null) 'ai_consent_at': aiConsentAt,
      if (aiConsentVersion != null) 'ai_consent_version': aiConsentVersion,
      if (onboardedAt != null) 'onboarded_at': onboardedAt,
      if (lastSeenAt != null) 'last_seen_at': lastSeenAt,
      if (nextRefreshAt != null) 'next_refresh_at': nextRefreshAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProfilesCompanion copyWith({
    Value<String>? id,
    Value<String?>? displayName,
    Value<String>? locale,
    Value<String>? timezone,
    Value<String>? theme,
    Value<String>? dayRollover,
    Value<String>? dayStart,
    Value<String>? eveningStart,
    Value<String>? eveningDigestAt,
    Value<String>? quietFrom,
    Value<String>? quietTo,
    Value<String?>? mainBlock,
    Value<bool>? reduceMotion,
    Value<String>? settings,
    Value<DateTime?>? aiConsentAt,
    Value<String?>? aiConsentVersion,
    Value<DateTime?>? onboardedAt,
    Value<DateTime?>? lastSeenAt,
    Value<DateTime?>? nextRefreshAt,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return ProfilesCompanion(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      locale: locale ?? this.locale,
      timezone: timezone ?? this.timezone,
      theme: theme ?? this.theme,
      dayRollover: dayRollover ?? this.dayRollover,
      dayStart: dayStart ?? this.dayStart,
      eveningStart: eveningStart ?? this.eveningStart,
      eveningDigestAt: eveningDigestAt ?? this.eveningDigestAt,
      quietFrom: quietFrom ?? this.quietFrom,
      quietTo: quietTo ?? this.quietTo,
      mainBlock: mainBlock ?? this.mainBlock,
      reduceMotion: reduceMotion ?? this.reduceMotion,
      settings: settings ?? this.settings,
      aiConsentAt: aiConsentAt ?? this.aiConsentAt,
      aiConsentVersion: aiConsentVersion ?? this.aiConsentVersion,
      onboardedAt: onboardedAt ?? this.onboardedAt,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      nextRefreshAt: nextRefreshAt ?? this.nextRefreshAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (locale.present) {
      map['locale'] = Variable<String>(locale.value);
    }
    if (timezone.present) {
      map['timezone'] = Variable<String>(timezone.value);
    }
    if (theme.present) {
      map['theme'] = Variable<String>(theme.value);
    }
    if (dayRollover.present) {
      map['day_rollover'] = Variable<String>(dayRollover.value);
    }
    if (dayStart.present) {
      map['day_start'] = Variable<String>(dayStart.value);
    }
    if (eveningStart.present) {
      map['evening_start'] = Variable<String>(eveningStart.value);
    }
    if (eveningDigestAt.present) {
      map['evening_digest_at'] = Variable<String>(eveningDigestAt.value);
    }
    if (quietFrom.present) {
      map['quiet_from'] = Variable<String>(quietFrom.value);
    }
    if (quietTo.present) {
      map['quiet_to'] = Variable<String>(quietTo.value);
    }
    if (mainBlock.present) {
      map['main_block'] = Variable<String>(mainBlock.value);
    }
    if (reduceMotion.present) {
      map['reduce_motion'] = Variable<bool>(reduceMotion.value);
    }
    if (settings.present) {
      map['settings'] = Variable<String>(settings.value);
    }
    if (aiConsentAt.present) {
      map['ai_consent_at'] = Variable<DateTime>(aiConsentAt.value);
    }
    if (aiConsentVersion.present) {
      map['ai_consent_version'] = Variable<String>(aiConsentVersion.value);
    }
    if (onboardedAt.present) {
      map['onboarded_at'] = Variable<DateTime>(onboardedAt.value);
    }
    if (lastSeenAt.present) {
      map['last_seen_at'] = Variable<DateTime>(lastSeenAt.value);
    }
    if (nextRefreshAt.present) {
      map['next_refresh_at'] = Variable<DateTime>(nextRefreshAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProfilesCompanion(')
          ..write('id: $id, ')
          ..write('displayName: $displayName, ')
          ..write('locale: $locale, ')
          ..write('timezone: $timezone, ')
          ..write('theme: $theme, ')
          ..write('dayRollover: $dayRollover, ')
          ..write('dayStart: $dayStart, ')
          ..write('eveningStart: $eveningStart, ')
          ..write('eveningDigestAt: $eveningDigestAt, ')
          ..write('quietFrom: $quietFrom, ')
          ..write('quietTo: $quietTo, ')
          ..write('mainBlock: $mainBlock, ')
          ..write('reduceMotion: $reduceMotion, ')
          ..write('settings: $settings, ')
          ..write('aiConsentAt: $aiConsentAt, ')
          ..write('aiConsentVersion: $aiConsentVersion, ')
          ..write('onboardedAt: $onboardedAt, ')
          ..write('lastSeenAt: $lastSeenAt, ')
          ..write('nextRefreshAt: $nextRefreshAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TilesTable extends Tiles with TableInfo<$TilesTable, TileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('sparkle'),
  );
  static const VerificationMeta _tintMeta = const VerificationMeta('tint');
  @override
  late final GeneratedColumn<String> tint = GeneratedColumn<String>(
    'tint',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('lavender'),
  );
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<String> size = GeneratedColumn<String>(
    'size',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('medium'),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _userPositionedMeta = const VerificationMeta(
    'userPositioned',
  );
  @override
  late final GeneratedColumn<bool> userPositioned = GeneratedColumn<bool>(
    'user_positioned',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("user_positioned" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _pinnedMeta = const VerificationMeta('pinned');
  @override
  late final GeneratedColumn<String> pinned = GeneratedColumn<String>(
    'pinned',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('none'),
  );
  static const VerificationMeta _attentionMeta = const VerificationMeta(
    'attention',
  );
  @override
  late final GeneratedColumn<String> attention = GeneratedColumn<String>(
    'attention',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('calm'),
  );
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('active'),
  );
  static const VerificationMeta _blocksMeta = const VerificationMeta('blocks');
  @override
  late final GeneratedColumn<String> blocks = GeneratedColumn<String>(
    'blocks',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _statusTextMeta = const VerificationMeta(
    'statusText',
  );
  @override
  late final GeneratedColumn<String> statusText = GeneratedColumn<String>(
    'status_text',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusValidUntilMeta = const VerificationMeta(
    'statusValidUntil',
  );
  @override
  late final GeneratedColumn<DateTime> statusValidUntil =
      GeneratedColumn<DateTime>(
        'status_valid_until',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _nextUpMeta = const VerificationMeta('nextUp');
  @override
  late final GeneratedColumn<String> nextUp = GeneratedColumn<String>(
    'next_up',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _generatedAtMeta = const VerificationMeta(
    'generatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> generatedAt = GeneratedColumn<DateTime>(
    'generated_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _refreshAfterMeta = const VerificationMeta(
    'refreshAfter',
  );
  @override
  late final GeneratedColumn<DateTime> refreshAfter = GeneratedColumn<DateTime>(
    'refresh_after',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastActivityAtMeta = const VerificationMeta(
    'lastActivityAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastActivityAt =
      GeneratedColumn<DateTime>(
        'last_activity_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
        defaultValue: currentDateAndTime,
      );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    key,
    title,
    icon,
    tint,
    size,
    position,
    userPositioned,
    pinned,
    attention,
    state,
    blocks,
    statusText,
    statusValidUntil,
    nextUp,
    generatedAt,
    refreshAfter,
    lastActivityAt,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<TileRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    }
    if (data.containsKey('tint')) {
      context.handle(
        _tintMeta,
        tint.isAcceptableOrUnknown(data['tint']!, _tintMeta),
      );
    }
    if (data.containsKey('size')) {
      context.handle(
        _sizeMeta,
        size.isAcceptableOrUnknown(data['size']!, _sizeMeta),
      );
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    }
    if (data.containsKey('user_positioned')) {
      context.handle(
        _userPositionedMeta,
        userPositioned.isAcceptableOrUnknown(
          data['user_positioned']!,
          _userPositionedMeta,
        ),
      );
    }
    if (data.containsKey('pinned')) {
      context.handle(
        _pinnedMeta,
        pinned.isAcceptableOrUnknown(data['pinned']!, _pinnedMeta),
      );
    }
    if (data.containsKey('attention')) {
      context.handle(
        _attentionMeta,
        attention.isAcceptableOrUnknown(data['attention']!, _attentionMeta),
      );
    }
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    }
    if (data.containsKey('blocks')) {
      context.handle(
        _blocksMeta,
        blocks.isAcceptableOrUnknown(data['blocks']!, _blocksMeta),
      );
    }
    if (data.containsKey('status_text')) {
      context.handle(
        _statusTextMeta,
        statusText.isAcceptableOrUnknown(data['status_text']!, _statusTextMeta),
      );
    }
    if (data.containsKey('status_valid_until')) {
      context.handle(
        _statusValidUntilMeta,
        statusValidUntil.isAcceptableOrUnknown(
          data['status_valid_until']!,
          _statusValidUntilMeta,
        ),
      );
    }
    if (data.containsKey('next_up')) {
      context.handle(
        _nextUpMeta,
        nextUp.isAcceptableOrUnknown(data['next_up']!, _nextUpMeta),
      );
    }
    if (data.containsKey('generated_at')) {
      context.handle(
        _generatedAtMeta,
        generatedAt.isAcceptableOrUnknown(
          data['generated_at']!,
          _generatedAtMeta,
        ),
      );
    }
    if (data.containsKey('refresh_after')) {
      context.handle(
        _refreshAfterMeta,
        refreshAfter.isAcceptableOrUnknown(
          data['refresh_after']!,
          _refreshAfterMeta,
        ),
      );
    }
    if (data.containsKey('last_activity_at')) {
      context.handle(
        _lastActivityAtMeta,
        lastActivityAt.isAcceptableOrUnknown(
          data['last_activity_at']!,
          _lastActivityAtMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TileRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      )!,
      tint: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tint'],
      )!,
      size: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}size'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      userPositioned: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}user_positioned'],
      )!,
      pinned: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pinned'],
      )!,
      attention: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}attention'],
      )!,
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
      blocks: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}blocks'],
      )!,
      statusText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status_text'],
      ),
      statusValidUntil: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}status_valid_until'],
      ),
      nextUp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}next_up'],
      ),
      generatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}generated_at'],
      ),
      refreshAfter: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}refresh_after'],
      ),
      lastActivityAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_activity_at'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $TilesTable createAlias(String alias) {
    return $TilesTable(attachedDatabase, alias);
  }
}

class TileRow extends DataClass implements Insertable<TileRow> {
  final String id;
  final String userId;
  final String key;
  final String title;
  final String icon;
  final String tint;
  final String size;
  final int position;
  final bool userPositioned;
  final String pinned;
  final String attention;
  final String state;
  final String blocks;
  final String? statusText;
  final DateTime? statusValidUntil;
  final String? nextUp;
  final DateTime? generatedAt;
  final DateTime? refreshAfter;
  final DateTime lastActivityAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  const TileRow({
    required this.id,
    required this.userId,
    required this.key,
    required this.title,
    required this.icon,
    required this.tint,
    required this.size,
    required this.position,
    required this.userPositioned,
    required this.pinned,
    required this.attention,
    required this.state,
    required this.blocks,
    this.statusText,
    this.statusValidUntil,
    this.nextUp,
    this.generatedAt,
    this.refreshAfter,
    required this.lastActivityAt,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['user_id'] = Variable<String>(userId);
    map['key'] = Variable<String>(key);
    map['title'] = Variable<String>(title);
    map['icon'] = Variable<String>(icon);
    map['tint'] = Variable<String>(tint);
    map['size'] = Variable<String>(size);
    map['position'] = Variable<int>(position);
    map['user_positioned'] = Variable<bool>(userPositioned);
    map['pinned'] = Variable<String>(pinned);
    map['attention'] = Variable<String>(attention);
    map['state'] = Variable<String>(state);
    map['blocks'] = Variable<String>(blocks);
    if (!nullToAbsent || statusText != null) {
      map['status_text'] = Variable<String>(statusText);
    }
    if (!nullToAbsent || statusValidUntil != null) {
      map['status_valid_until'] = Variable<DateTime>(statusValidUntil);
    }
    if (!nullToAbsent || nextUp != null) {
      map['next_up'] = Variable<String>(nextUp);
    }
    if (!nullToAbsent || generatedAt != null) {
      map['generated_at'] = Variable<DateTime>(generatedAt);
    }
    if (!nullToAbsent || refreshAfter != null) {
      map['refresh_after'] = Variable<DateTime>(refreshAfter);
    }
    map['last_activity_at'] = Variable<DateTime>(lastActivityAt);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  TilesCompanion toCompanion(bool nullToAbsent) {
    return TilesCompanion(
      id: Value(id),
      userId: Value(userId),
      key: Value(key),
      title: Value(title),
      icon: Value(icon),
      tint: Value(tint),
      size: Value(size),
      position: Value(position),
      userPositioned: Value(userPositioned),
      pinned: Value(pinned),
      attention: Value(attention),
      state: Value(state),
      blocks: Value(blocks),
      statusText: statusText == null && nullToAbsent
          ? const Value.absent()
          : Value(statusText),
      statusValidUntil: statusValidUntil == null && nullToAbsent
          ? const Value.absent()
          : Value(statusValidUntil),
      nextUp: nextUp == null && nullToAbsent
          ? const Value.absent()
          : Value(nextUp),
      generatedAt: generatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(generatedAt),
      refreshAfter: refreshAfter == null && nullToAbsent
          ? const Value.absent()
          : Value(refreshAfter),
      lastActivityAt: Value(lastActivityAt),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory TileRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TileRow(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['user_id']),
      key: serializer.fromJson<String>(json['key']),
      title: serializer.fromJson<String>(json['title']),
      icon: serializer.fromJson<String>(json['icon']),
      tint: serializer.fromJson<String>(json['tint']),
      size: serializer.fromJson<String>(json['size']),
      position: serializer.fromJson<int>(json['position']),
      userPositioned: serializer.fromJson<bool>(json['user_positioned']),
      pinned: serializer.fromJson<String>(json['pinned']),
      attention: serializer.fromJson<String>(json['attention']),
      state: serializer.fromJson<String>(json['state']),
      blocks: serializer.fromJson<String>(json['blocks']),
      statusText: serializer.fromJson<String?>(json['status_text']),
      statusValidUntil: serializer.fromJson<DateTime?>(
        json['status_valid_until'],
      ),
      nextUp: serializer.fromJson<String?>(json['next_up']),
      generatedAt: serializer.fromJson<DateTime?>(json['generated_at']),
      refreshAfter: serializer.fromJson<DateTime?>(json['refresh_after']),
      lastActivityAt: serializer.fromJson<DateTime>(json['last_activity_at']),
      createdAt: serializer.fromJson<DateTime>(json['created_at']),
      updatedAt: serializer.fromJson<DateTime>(json['updated_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'user_id': serializer.toJson<String>(userId),
      'key': serializer.toJson<String>(key),
      'title': serializer.toJson<String>(title),
      'icon': serializer.toJson<String>(icon),
      'tint': serializer.toJson<String>(tint),
      'size': serializer.toJson<String>(size),
      'position': serializer.toJson<int>(position),
      'user_positioned': serializer.toJson<bool>(userPositioned),
      'pinned': serializer.toJson<String>(pinned),
      'attention': serializer.toJson<String>(attention),
      'state': serializer.toJson<String>(state),
      'blocks': serializer.toJson<String>(blocks),
      'status_text': serializer.toJson<String?>(statusText),
      'status_valid_until': serializer.toJson<DateTime?>(statusValidUntil),
      'next_up': serializer.toJson<String?>(nextUp),
      'generated_at': serializer.toJson<DateTime?>(generatedAt),
      'refresh_after': serializer.toJson<DateTime?>(refreshAfter),
      'last_activity_at': serializer.toJson<DateTime>(lastActivityAt),
      'created_at': serializer.toJson<DateTime>(createdAt),
      'updated_at': serializer.toJson<DateTime>(updatedAt),
    };
  }

  TileRow copyWith({
    String? id,
    String? userId,
    String? key,
    String? title,
    String? icon,
    String? tint,
    String? size,
    int? position,
    bool? userPositioned,
    String? pinned,
    String? attention,
    String? state,
    String? blocks,
    Value<String?> statusText = const Value.absent(),
    Value<DateTime?> statusValidUntil = const Value.absent(),
    Value<String?> nextUp = const Value.absent(),
    Value<DateTime?> generatedAt = const Value.absent(),
    Value<DateTime?> refreshAfter = const Value.absent(),
    DateTime? lastActivityAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => TileRow(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    key: key ?? this.key,
    title: title ?? this.title,
    icon: icon ?? this.icon,
    tint: tint ?? this.tint,
    size: size ?? this.size,
    position: position ?? this.position,
    userPositioned: userPositioned ?? this.userPositioned,
    pinned: pinned ?? this.pinned,
    attention: attention ?? this.attention,
    state: state ?? this.state,
    blocks: blocks ?? this.blocks,
    statusText: statusText.present ? statusText.value : this.statusText,
    statusValidUntil: statusValidUntil.present
        ? statusValidUntil.value
        : this.statusValidUntil,
    nextUp: nextUp.present ? nextUp.value : this.nextUp,
    generatedAt: generatedAt.present ? generatedAt.value : this.generatedAt,
    refreshAfter: refreshAfter.present ? refreshAfter.value : this.refreshAfter,
    lastActivityAt: lastActivityAt ?? this.lastActivityAt,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  TileRow copyWithCompanion(TilesCompanion data) {
    return TileRow(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      key: data.key.present ? data.key.value : this.key,
      title: data.title.present ? data.title.value : this.title,
      icon: data.icon.present ? data.icon.value : this.icon,
      tint: data.tint.present ? data.tint.value : this.tint,
      size: data.size.present ? data.size.value : this.size,
      position: data.position.present ? data.position.value : this.position,
      userPositioned: data.userPositioned.present
          ? data.userPositioned.value
          : this.userPositioned,
      pinned: data.pinned.present ? data.pinned.value : this.pinned,
      attention: data.attention.present ? data.attention.value : this.attention,
      state: data.state.present ? data.state.value : this.state,
      blocks: data.blocks.present ? data.blocks.value : this.blocks,
      statusText: data.statusText.present
          ? data.statusText.value
          : this.statusText,
      statusValidUntil: data.statusValidUntil.present
          ? data.statusValidUntil.value
          : this.statusValidUntil,
      nextUp: data.nextUp.present ? data.nextUp.value : this.nextUp,
      generatedAt: data.generatedAt.present
          ? data.generatedAt.value
          : this.generatedAt,
      refreshAfter: data.refreshAfter.present
          ? data.refreshAfter.value
          : this.refreshAfter,
      lastActivityAt: data.lastActivityAt.present
          ? data.lastActivityAt.value
          : this.lastActivityAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TileRow(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('key: $key, ')
          ..write('title: $title, ')
          ..write('icon: $icon, ')
          ..write('tint: $tint, ')
          ..write('size: $size, ')
          ..write('position: $position, ')
          ..write('userPositioned: $userPositioned, ')
          ..write('pinned: $pinned, ')
          ..write('attention: $attention, ')
          ..write('state: $state, ')
          ..write('blocks: $blocks, ')
          ..write('statusText: $statusText, ')
          ..write('statusValidUntil: $statusValidUntil, ')
          ..write('nextUp: $nextUp, ')
          ..write('generatedAt: $generatedAt, ')
          ..write('refreshAfter: $refreshAfter, ')
          ..write('lastActivityAt: $lastActivityAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    userId,
    key,
    title,
    icon,
    tint,
    size,
    position,
    userPositioned,
    pinned,
    attention,
    state,
    blocks,
    statusText,
    statusValidUntil,
    nextUp,
    generatedAt,
    refreshAfter,
    lastActivityAt,
    createdAt,
    updatedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TileRow &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.key == this.key &&
          other.title == this.title &&
          other.icon == this.icon &&
          other.tint == this.tint &&
          other.size == this.size &&
          other.position == this.position &&
          other.userPositioned == this.userPositioned &&
          other.pinned == this.pinned &&
          other.attention == this.attention &&
          other.state == this.state &&
          other.blocks == this.blocks &&
          other.statusText == this.statusText &&
          other.statusValidUntil == this.statusValidUntil &&
          other.nextUp == this.nextUp &&
          other.generatedAt == this.generatedAt &&
          other.refreshAfter == this.refreshAfter &&
          other.lastActivityAt == this.lastActivityAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class TilesCompanion extends UpdateCompanion<TileRow> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> key;
  final Value<String> title;
  final Value<String> icon;
  final Value<String> tint;
  final Value<String> size;
  final Value<int> position;
  final Value<bool> userPositioned;
  final Value<String> pinned;
  final Value<String> attention;
  final Value<String> state;
  final Value<String> blocks;
  final Value<String?> statusText;
  final Value<DateTime?> statusValidUntil;
  final Value<String?> nextUp;
  final Value<DateTime?> generatedAt;
  final Value<DateTime?> refreshAfter;
  final Value<DateTime> lastActivityAt;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const TilesCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.key = const Value.absent(),
    this.title = const Value.absent(),
    this.icon = const Value.absent(),
    this.tint = const Value.absent(),
    this.size = const Value.absent(),
    this.position = const Value.absent(),
    this.userPositioned = const Value.absent(),
    this.pinned = const Value.absent(),
    this.attention = const Value.absent(),
    this.state = const Value.absent(),
    this.blocks = const Value.absent(),
    this.statusText = const Value.absent(),
    this.statusValidUntil = const Value.absent(),
    this.nextUp = const Value.absent(),
    this.generatedAt = const Value.absent(),
    this.refreshAfter = const Value.absent(),
    this.lastActivityAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TilesCompanion.insert({
    required String id,
    required String userId,
    required String key,
    required String title,
    this.icon = const Value.absent(),
    this.tint = const Value.absent(),
    this.size = const Value.absent(),
    this.position = const Value.absent(),
    this.userPositioned = const Value.absent(),
    this.pinned = const Value.absent(),
    this.attention = const Value.absent(),
    this.state = const Value.absent(),
    this.blocks = const Value.absent(),
    this.statusText = const Value.absent(),
    this.statusValidUntil = const Value.absent(),
    this.nextUp = const Value.absent(),
    this.generatedAt = const Value.absent(),
    this.refreshAfter = const Value.absent(),
    this.lastActivityAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       key = Value(key),
       title = Value(title);
  static Insertable<TileRow> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? key,
    Expression<String>? title,
    Expression<String>? icon,
    Expression<String>? tint,
    Expression<String>? size,
    Expression<int>? position,
    Expression<bool>? userPositioned,
    Expression<String>? pinned,
    Expression<String>? attention,
    Expression<String>? state,
    Expression<String>? blocks,
    Expression<String>? statusText,
    Expression<DateTime>? statusValidUntil,
    Expression<String>? nextUp,
    Expression<DateTime>? generatedAt,
    Expression<DateTime>? refreshAfter,
    Expression<DateTime>? lastActivityAt,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (key != null) 'key': key,
      if (title != null) 'title': title,
      if (icon != null) 'icon': icon,
      if (tint != null) 'tint': tint,
      if (size != null) 'size': size,
      if (position != null) 'position': position,
      if (userPositioned != null) 'user_positioned': userPositioned,
      if (pinned != null) 'pinned': pinned,
      if (attention != null) 'attention': attention,
      if (state != null) 'state': state,
      if (blocks != null) 'blocks': blocks,
      if (statusText != null) 'status_text': statusText,
      if (statusValidUntil != null) 'status_valid_until': statusValidUntil,
      if (nextUp != null) 'next_up': nextUp,
      if (generatedAt != null) 'generated_at': generatedAt,
      if (refreshAfter != null) 'refresh_after': refreshAfter,
      if (lastActivityAt != null) 'last_activity_at': lastActivityAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TilesCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? key,
    Value<String>? title,
    Value<String>? icon,
    Value<String>? tint,
    Value<String>? size,
    Value<int>? position,
    Value<bool>? userPositioned,
    Value<String>? pinned,
    Value<String>? attention,
    Value<String>? state,
    Value<String>? blocks,
    Value<String?>? statusText,
    Value<DateTime?>? statusValidUntil,
    Value<String?>? nextUp,
    Value<DateTime?>? generatedAt,
    Value<DateTime?>? refreshAfter,
    Value<DateTime>? lastActivityAt,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return TilesCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      key: key ?? this.key,
      title: title ?? this.title,
      icon: icon ?? this.icon,
      tint: tint ?? this.tint,
      size: size ?? this.size,
      position: position ?? this.position,
      userPositioned: userPositioned ?? this.userPositioned,
      pinned: pinned ?? this.pinned,
      attention: attention ?? this.attention,
      state: state ?? this.state,
      blocks: blocks ?? this.blocks,
      statusText: statusText ?? this.statusText,
      statusValidUntil: statusValidUntil ?? this.statusValidUntil,
      nextUp: nextUp ?? this.nextUp,
      generatedAt: generatedAt ?? this.generatedAt,
      refreshAfter: refreshAfter ?? this.refreshAfter,
      lastActivityAt: lastActivityAt ?? this.lastActivityAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (tint.present) {
      map['tint'] = Variable<String>(tint.value);
    }
    if (size.present) {
      map['size'] = Variable<String>(size.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (userPositioned.present) {
      map['user_positioned'] = Variable<bool>(userPositioned.value);
    }
    if (pinned.present) {
      map['pinned'] = Variable<String>(pinned.value);
    }
    if (attention.present) {
      map['attention'] = Variable<String>(attention.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (blocks.present) {
      map['blocks'] = Variable<String>(blocks.value);
    }
    if (statusText.present) {
      map['status_text'] = Variable<String>(statusText.value);
    }
    if (statusValidUntil.present) {
      map['status_valid_until'] = Variable<DateTime>(statusValidUntil.value);
    }
    if (nextUp.present) {
      map['next_up'] = Variable<String>(nextUp.value);
    }
    if (generatedAt.present) {
      map['generated_at'] = Variable<DateTime>(generatedAt.value);
    }
    if (refreshAfter.present) {
      map['refresh_after'] = Variable<DateTime>(refreshAfter.value);
    }
    if (lastActivityAt.present) {
      map['last_activity_at'] = Variable<DateTime>(lastActivityAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TilesCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('key: $key, ')
          ..write('title: $title, ')
          ..write('icon: $icon, ')
          ..write('tint: $tint, ')
          ..write('size: $size, ')
          ..write('position: $position, ')
          ..write('userPositioned: $userPositioned, ')
          ..write('pinned: $pinned, ')
          ..write('attention: $attention, ')
          ..write('state: $state, ')
          ..write('blocks: $blocks, ')
          ..write('statusText: $statusText, ')
          ..write('statusValidUntil: $statusValidUntil, ')
          ..write('nextUp: $nextUp, ')
          ..write('generatedAt: $generatedAt, ')
          ..write('refreshAfter: $refreshAfter, ')
          ..write('lastActivityAt: $lastActivityAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ItemsTable extends Items with TableInfo<$ItemsTable, Item> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tileIdMeta = const VerificationMeta('tileId');
  @override
  late final GeneratedColumn<String> tileId = GeneratedColumn<String>(
    'tile_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _detailsMeta = const VerificationMeta(
    'details',
  );
  @override
  late final GeneratedColumn<String> details = GeneratedColumn<String>(
    'details',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dueDateMeta = const VerificationMeta(
    'dueDate',
  );
  @override
  late final GeneratedColumn<String> dueDate = GeneratedColumn<String>(
    'due_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dueTimeMeta = const VerificationMeta(
    'dueTime',
  );
  @override
  late final GeneratedColumn<String> dueTime = GeneratedColumn<String>(
    'due_time',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dueWindowMeta = const VerificationMeta(
    'dueWindow',
  );
  @override
  late final GeneratedColumn<String> dueWindow = GeneratedColumn<String>(
    'due_window',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _estimatedMinMeta = const VerificationMeta(
    'estimatedMin',
  );
  @override
  late final GeneratedColumn<int> estimatedMin = GeneratedColumn<int>(
    'estimated_min',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _priorityMeta = const VerificationMeta(
    'priority',
  );
  @override
  late final GeneratedColumn<int> priority = GeneratedColumn<int>(
    'priority',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(2),
  );
  static const VerificationMeta _doneAtMeta = const VerificationMeta('doneAt');
  @override
  late final GeneratedColumn<DateTime> doneAt = GeneratedColumn<DateTime>(
    'done_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _resurfaceAtMeta = const VerificationMeta(
    'resurfaceAt',
  );
  @override
  late final GeneratedColumn<DateTime> resurfaceAt = GeneratedColumn<DateTime>(
    'resurface_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _resurfaceCountMeta = const VerificationMeta(
    'resurfaceCount',
  );
  @override
  late final GeneratedColumn<int> resurfaceCount = GeneratedColumn<int>(
    'resurface_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    tileId,
    kind,
    title,
    details,
    dueDate,
    dueTime,
    dueWindow,
    estimatedMin,
    priority,
    doneAt,
    resurfaceAt,
    resurfaceCount,
    deletedAt,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'items';
  @override
  VerificationContext validateIntegrity(
    Insertable<Item> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('tile_id')) {
      context.handle(
        _tileIdMeta,
        tileId.isAcceptableOrUnknown(data['tile_id']!, _tileIdMeta),
      );
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('details')) {
      context.handle(
        _detailsMeta,
        details.isAcceptableOrUnknown(data['details']!, _detailsMeta),
      );
    }
    if (data.containsKey('due_date')) {
      context.handle(
        _dueDateMeta,
        dueDate.isAcceptableOrUnknown(data['due_date']!, _dueDateMeta),
      );
    }
    if (data.containsKey('due_time')) {
      context.handle(
        _dueTimeMeta,
        dueTime.isAcceptableOrUnknown(data['due_time']!, _dueTimeMeta),
      );
    }
    if (data.containsKey('due_window')) {
      context.handle(
        _dueWindowMeta,
        dueWindow.isAcceptableOrUnknown(data['due_window']!, _dueWindowMeta),
      );
    }
    if (data.containsKey('estimated_min')) {
      context.handle(
        _estimatedMinMeta,
        estimatedMin.isAcceptableOrUnknown(
          data['estimated_min']!,
          _estimatedMinMeta,
        ),
      );
    }
    if (data.containsKey('priority')) {
      context.handle(
        _priorityMeta,
        priority.isAcceptableOrUnknown(data['priority']!, _priorityMeta),
      );
    }
    if (data.containsKey('done_at')) {
      context.handle(
        _doneAtMeta,
        doneAt.isAcceptableOrUnknown(data['done_at']!, _doneAtMeta),
      );
    }
    if (data.containsKey('resurface_at')) {
      context.handle(
        _resurfaceAtMeta,
        resurfaceAt.isAcceptableOrUnknown(
          data['resurface_at']!,
          _resurfaceAtMeta,
        ),
      );
    }
    if (data.containsKey('resurface_count')) {
      context.handle(
        _resurfaceCountMeta,
        resurfaceCount.isAcceptableOrUnknown(
          data['resurface_count']!,
          _resurfaceCountMeta,
        ),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Item map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Item(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      tileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tile_id'],
      ),
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      details: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}details'],
      ),
      dueDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}due_date'],
      ),
      dueTime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}due_time'],
      ),
      dueWindow: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}due_window'],
      ),
      estimatedMin: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}estimated_min'],
      ),
      priority: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}priority'],
      )!,
      doneAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}done_at'],
      ),
      resurfaceAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}resurface_at'],
      ),
      resurfaceCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}resurface_count'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ItemsTable createAlias(String alias) {
    return $ItemsTable(attachedDatabase, alias);
  }
}

class Item extends DataClass implements Insertable<Item> {
  final String id;
  final String userId;
  final String? tileId;
  final String kind;
  final String title;
  final String? details;
  final String? dueDate;
  final String? dueTime;
  final String? dueWindow;
  final int? estimatedMin;
  final int priority;
  final DateTime? doneAt;
  final DateTime? resurfaceAt;
  final int resurfaceCount;
  final DateTime? deletedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  const Item({
    required this.id,
    required this.userId,
    this.tileId,
    required this.kind,
    required this.title,
    this.details,
    this.dueDate,
    this.dueTime,
    this.dueWindow,
    this.estimatedMin,
    required this.priority,
    this.doneAt,
    this.resurfaceAt,
    required this.resurfaceCount,
    this.deletedAt,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['user_id'] = Variable<String>(userId);
    if (!nullToAbsent || tileId != null) {
      map['tile_id'] = Variable<String>(tileId);
    }
    map['kind'] = Variable<String>(kind);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || details != null) {
      map['details'] = Variable<String>(details);
    }
    if (!nullToAbsent || dueDate != null) {
      map['due_date'] = Variable<String>(dueDate);
    }
    if (!nullToAbsent || dueTime != null) {
      map['due_time'] = Variable<String>(dueTime);
    }
    if (!nullToAbsent || dueWindow != null) {
      map['due_window'] = Variable<String>(dueWindow);
    }
    if (!nullToAbsent || estimatedMin != null) {
      map['estimated_min'] = Variable<int>(estimatedMin);
    }
    map['priority'] = Variable<int>(priority);
    if (!nullToAbsent || doneAt != null) {
      map['done_at'] = Variable<DateTime>(doneAt);
    }
    if (!nullToAbsent || resurfaceAt != null) {
      map['resurface_at'] = Variable<DateTime>(resurfaceAt);
    }
    map['resurface_count'] = Variable<int>(resurfaceCount);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  ItemsCompanion toCompanion(bool nullToAbsent) {
    return ItemsCompanion(
      id: Value(id),
      userId: Value(userId),
      tileId: tileId == null && nullToAbsent
          ? const Value.absent()
          : Value(tileId),
      kind: Value(kind),
      title: Value(title),
      details: details == null && nullToAbsent
          ? const Value.absent()
          : Value(details),
      dueDate: dueDate == null && nullToAbsent
          ? const Value.absent()
          : Value(dueDate),
      dueTime: dueTime == null && nullToAbsent
          ? const Value.absent()
          : Value(dueTime),
      dueWindow: dueWindow == null && nullToAbsent
          ? const Value.absent()
          : Value(dueWindow),
      estimatedMin: estimatedMin == null && nullToAbsent
          ? const Value.absent()
          : Value(estimatedMin),
      priority: Value(priority),
      doneAt: doneAt == null && nullToAbsent
          ? const Value.absent()
          : Value(doneAt),
      resurfaceAt: resurfaceAt == null && nullToAbsent
          ? const Value.absent()
          : Value(resurfaceAt),
      resurfaceCount: Value(resurfaceCount),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory Item.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Item(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['user_id']),
      tileId: serializer.fromJson<String?>(json['tile_id']),
      kind: serializer.fromJson<String>(json['kind']),
      title: serializer.fromJson<String>(json['title']),
      details: serializer.fromJson<String?>(json['details']),
      dueDate: serializer.fromJson<String?>(json['due_date']),
      dueTime: serializer.fromJson<String?>(json['due_time']),
      dueWindow: serializer.fromJson<String?>(json['due_window']),
      estimatedMin: serializer.fromJson<int?>(json['estimated_min']),
      priority: serializer.fromJson<int>(json['priority']),
      doneAt: serializer.fromJson<DateTime?>(json['done_at']),
      resurfaceAt: serializer.fromJson<DateTime?>(json['resurface_at']),
      resurfaceCount: serializer.fromJson<int>(json['resurface_count']),
      deletedAt: serializer.fromJson<DateTime?>(json['deleted_at']),
      createdAt: serializer.fromJson<DateTime>(json['created_at']),
      updatedAt: serializer.fromJson<DateTime>(json['updated_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'user_id': serializer.toJson<String>(userId),
      'tile_id': serializer.toJson<String?>(tileId),
      'kind': serializer.toJson<String>(kind),
      'title': serializer.toJson<String>(title),
      'details': serializer.toJson<String?>(details),
      'due_date': serializer.toJson<String?>(dueDate),
      'due_time': serializer.toJson<String?>(dueTime),
      'due_window': serializer.toJson<String?>(dueWindow),
      'estimated_min': serializer.toJson<int?>(estimatedMin),
      'priority': serializer.toJson<int>(priority),
      'done_at': serializer.toJson<DateTime?>(doneAt),
      'resurface_at': serializer.toJson<DateTime?>(resurfaceAt),
      'resurface_count': serializer.toJson<int>(resurfaceCount),
      'deleted_at': serializer.toJson<DateTime?>(deletedAt),
      'created_at': serializer.toJson<DateTime>(createdAt),
      'updated_at': serializer.toJson<DateTime>(updatedAt),
    };
  }

  Item copyWith({
    String? id,
    String? userId,
    Value<String?> tileId = const Value.absent(),
    String? kind,
    String? title,
    Value<String?> details = const Value.absent(),
    Value<String?> dueDate = const Value.absent(),
    Value<String?> dueTime = const Value.absent(),
    Value<String?> dueWindow = const Value.absent(),
    Value<int?> estimatedMin = const Value.absent(),
    int? priority,
    Value<DateTime?> doneAt = const Value.absent(),
    Value<DateTime?> resurfaceAt = const Value.absent(),
    int? resurfaceCount,
    Value<DateTime?> deletedAt = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => Item(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    tileId: tileId.present ? tileId.value : this.tileId,
    kind: kind ?? this.kind,
    title: title ?? this.title,
    details: details.present ? details.value : this.details,
    dueDate: dueDate.present ? dueDate.value : this.dueDate,
    dueTime: dueTime.present ? dueTime.value : this.dueTime,
    dueWindow: dueWindow.present ? dueWindow.value : this.dueWindow,
    estimatedMin: estimatedMin.present ? estimatedMin.value : this.estimatedMin,
    priority: priority ?? this.priority,
    doneAt: doneAt.present ? doneAt.value : this.doneAt,
    resurfaceAt: resurfaceAt.present ? resurfaceAt.value : this.resurfaceAt,
    resurfaceCount: resurfaceCount ?? this.resurfaceCount,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Item copyWithCompanion(ItemsCompanion data) {
    return Item(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      tileId: data.tileId.present ? data.tileId.value : this.tileId,
      kind: data.kind.present ? data.kind.value : this.kind,
      title: data.title.present ? data.title.value : this.title,
      details: data.details.present ? data.details.value : this.details,
      dueDate: data.dueDate.present ? data.dueDate.value : this.dueDate,
      dueTime: data.dueTime.present ? data.dueTime.value : this.dueTime,
      dueWindow: data.dueWindow.present ? data.dueWindow.value : this.dueWindow,
      estimatedMin: data.estimatedMin.present
          ? data.estimatedMin.value
          : this.estimatedMin,
      priority: data.priority.present ? data.priority.value : this.priority,
      doneAt: data.doneAt.present ? data.doneAt.value : this.doneAt,
      resurfaceAt: data.resurfaceAt.present
          ? data.resurfaceAt.value
          : this.resurfaceAt,
      resurfaceCount: data.resurfaceCount.present
          ? data.resurfaceCount.value
          : this.resurfaceCount,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Item(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('tileId: $tileId, ')
          ..write('kind: $kind, ')
          ..write('title: $title, ')
          ..write('details: $details, ')
          ..write('dueDate: $dueDate, ')
          ..write('dueTime: $dueTime, ')
          ..write('dueWindow: $dueWindow, ')
          ..write('estimatedMin: $estimatedMin, ')
          ..write('priority: $priority, ')
          ..write('doneAt: $doneAt, ')
          ..write('resurfaceAt: $resurfaceAt, ')
          ..write('resurfaceCount: $resurfaceCount, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    userId,
    tileId,
    kind,
    title,
    details,
    dueDate,
    dueTime,
    dueWindow,
    estimatedMin,
    priority,
    doneAt,
    resurfaceAt,
    resurfaceCount,
    deletedAt,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Item &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.tileId == this.tileId &&
          other.kind == this.kind &&
          other.title == this.title &&
          other.details == this.details &&
          other.dueDate == this.dueDate &&
          other.dueTime == this.dueTime &&
          other.dueWindow == this.dueWindow &&
          other.estimatedMin == this.estimatedMin &&
          other.priority == this.priority &&
          other.doneAt == this.doneAt &&
          other.resurfaceAt == this.resurfaceAt &&
          other.resurfaceCount == this.resurfaceCount &&
          other.deletedAt == this.deletedAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class ItemsCompanion extends UpdateCompanion<Item> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String?> tileId;
  final Value<String> kind;
  final Value<String> title;
  final Value<String?> details;
  final Value<String?> dueDate;
  final Value<String?> dueTime;
  final Value<String?> dueWindow;
  final Value<int?> estimatedMin;
  final Value<int> priority;
  final Value<DateTime?> doneAt;
  final Value<DateTime?> resurfaceAt;
  final Value<int> resurfaceCount;
  final Value<DateTime?> deletedAt;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const ItemsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.tileId = const Value.absent(),
    this.kind = const Value.absent(),
    this.title = const Value.absent(),
    this.details = const Value.absent(),
    this.dueDate = const Value.absent(),
    this.dueTime = const Value.absent(),
    this.dueWindow = const Value.absent(),
    this.estimatedMin = const Value.absent(),
    this.priority = const Value.absent(),
    this.doneAt = const Value.absent(),
    this.resurfaceAt = const Value.absent(),
    this.resurfaceCount = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ItemsCompanion.insert({
    required String id,
    required String userId,
    this.tileId = const Value.absent(),
    required String kind,
    required String title,
    this.details = const Value.absent(),
    this.dueDate = const Value.absent(),
    this.dueTime = const Value.absent(),
    this.dueWindow = const Value.absent(),
    this.estimatedMin = const Value.absent(),
    this.priority = const Value.absent(),
    this.doneAt = const Value.absent(),
    this.resurfaceAt = const Value.absent(),
    this.resurfaceCount = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       kind = Value(kind),
       title = Value(title);
  static Insertable<Item> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? tileId,
    Expression<String>? kind,
    Expression<String>? title,
    Expression<String>? details,
    Expression<String>? dueDate,
    Expression<String>? dueTime,
    Expression<String>? dueWindow,
    Expression<int>? estimatedMin,
    Expression<int>? priority,
    Expression<DateTime>? doneAt,
    Expression<DateTime>? resurfaceAt,
    Expression<int>? resurfaceCount,
    Expression<DateTime>? deletedAt,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (tileId != null) 'tile_id': tileId,
      if (kind != null) 'kind': kind,
      if (title != null) 'title': title,
      if (details != null) 'details': details,
      if (dueDate != null) 'due_date': dueDate,
      if (dueTime != null) 'due_time': dueTime,
      if (dueWindow != null) 'due_window': dueWindow,
      if (estimatedMin != null) 'estimated_min': estimatedMin,
      if (priority != null) 'priority': priority,
      if (doneAt != null) 'done_at': doneAt,
      if (resurfaceAt != null) 'resurface_at': resurfaceAt,
      if (resurfaceCount != null) 'resurface_count': resurfaceCount,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String?>? tileId,
    Value<String>? kind,
    Value<String>? title,
    Value<String?>? details,
    Value<String?>? dueDate,
    Value<String?>? dueTime,
    Value<String?>? dueWindow,
    Value<int?>? estimatedMin,
    Value<int>? priority,
    Value<DateTime?>? doneAt,
    Value<DateTime?>? resurfaceAt,
    Value<int>? resurfaceCount,
    Value<DateTime?>? deletedAt,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return ItemsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      tileId: tileId ?? this.tileId,
      kind: kind ?? this.kind,
      title: title ?? this.title,
      details: details ?? this.details,
      dueDate: dueDate ?? this.dueDate,
      dueTime: dueTime ?? this.dueTime,
      dueWindow: dueWindow ?? this.dueWindow,
      estimatedMin: estimatedMin ?? this.estimatedMin,
      priority: priority ?? this.priority,
      doneAt: doneAt ?? this.doneAt,
      resurfaceAt: resurfaceAt ?? this.resurfaceAt,
      resurfaceCount: resurfaceCount ?? this.resurfaceCount,
      deletedAt: deletedAt ?? this.deletedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (tileId.present) {
      map['tile_id'] = Variable<String>(tileId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (details.present) {
      map['details'] = Variable<String>(details.value);
    }
    if (dueDate.present) {
      map['due_date'] = Variable<String>(dueDate.value);
    }
    if (dueTime.present) {
      map['due_time'] = Variable<String>(dueTime.value);
    }
    if (dueWindow.present) {
      map['due_window'] = Variable<String>(dueWindow.value);
    }
    if (estimatedMin.present) {
      map['estimated_min'] = Variable<int>(estimatedMin.value);
    }
    if (priority.present) {
      map['priority'] = Variable<int>(priority.value);
    }
    if (doneAt.present) {
      map['done_at'] = Variable<DateTime>(doneAt.value);
    }
    if (resurfaceAt.present) {
      map['resurface_at'] = Variable<DateTime>(resurfaceAt.value);
    }
    if (resurfaceCount.present) {
      map['resurface_count'] = Variable<int>(resurfaceCount.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ItemsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('tileId: $tileId, ')
          ..write('kind: $kind, ')
          ..write('title: $title, ')
          ..write('details: $details, ')
          ..write('dueDate: $dueDate, ')
          ..write('dueTime: $dueTime, ')
          ..write('dueWindow: $dueWindow, ')
          ..write('estimatedMin: $estimatedMin, ')
          ..write('priority: $priority, ')
          ..write('doneAt: $doneAt, ')
          ..write('resurfaceAt: $resurfaceAt, ')
          ..write('resurfaceCount: $resurfaceCount, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RoutinesTable extends Routines with TableInfo<$RoutinesTable, Routine> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RoutinesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tileIdMeta = const VerificationMeta('tileId');
  @override
  late final GeneratedColumn<String> tileId = GeneratedColumn<String>(
    'tile_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scheduleKindMeta = const VerificationMeta(
    'scheduleKind',
  );
  @override
  late final GeneratedColumn<String> scheduleKind = GeneratedColumn<String>(
    'schedule_kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rruleMeta = const VerificationMeta('rrule');
  @override
  late final GeneratedColumn<String> rrule = GeneratedColumn<String>(
    'rrule',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startsOnMeta = const VerificationMeta(
    'startsOn',
  );
  @override
  late final GeneratedColumn<String> startsOn = GeneratedColumn<String>(
    'starts_on',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _intervalDaysMeta = const VerificationMeta(
    'intervalDays',
  );
  @override
  late final GeneratedColumn<int> intervalDays = GeneratedColumn<int>(
    'interval_days',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _quotaCountMeta = const VerificationMeta(
    'quotaCount',
  );
  @override
  late final GeneratedColumn<int> quotaCount = GeneratedColumn<int>(
    'quota_count',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _quotaPeriodMeta = const VerificationMeta(
    'quotaPeriod',
  );
  @override
  late final GeneratedColumn<String> quotaPeriod = GeneratedColumn<String>(
    'quota_period',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('week'),
  );
  static const VerificationMeta _timeOfDayMeta = const VerificationMeta(
    'timeOfDay',
  );
  @override
  late final GeneratedColumn<String> timeOfDay = GeneratedColumn<String>(
    'time_of_day',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isBareMinimumMeta = const VerificationMeta(
    'isBareMinimum',
  );
  @override
  late final GeneratedColumn<bool> isBareMinimum = GeneratedColumn<bool>(
    'is_bare_minimum',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_bare_minimum" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _activeMeta = const VerificationMeta('active');
  @override
  late final GeneratedColumn<bool> active = GeneratedColumn<bool>(
    'active',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("active" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _nextDueOnMeta = const VerificationMeta(
    'nextDueOn',
  );
  @override
  late final GeneratedColumn<String> nextDueOn = GeneratedColumn<String>(
    'next_due_on',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    tileId,
    title,
    scheduleKind,
    rrule,
    startsOn,
    intervalDays,
    quotaCount,
    quotaPeriod,
    timeOfDay,
    isBareMinimum,
    active,
    nextDueOn,
    deletedAt,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'routines';
  @override
  VerificationContext validateIntegrity(
    Insertable<Routine> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('tile_id')) {
      context.handle(
        _tileIdMeta,
        tileId.isAcceptableOrUnknown(data['tile_id']!, _tileIdMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('schedule_kind')) {
      context.handle(
        _scheduleKindMeta,
        scheduleKind.isAcceptableOrUnknown(
          data['schedule_kind']!,
          _scheduleKindMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_scheduleKindMeta);
    }
    if (data.containsKey('rrule')) {
      context.handle(
        _rruleMeta,
        rrule.isAcceptableOrUnknown(data['rrule']!, _rruleMeta),
      );
    }
    if (data.containsKey('starts_on')) {
      context.handle(
        _startsOnMeta,
        startsOn.isAcceptableOrUnknown(data['starts_on']!, _startsOnMeta),
      );
    } else if (isInserting) {
      context.missing(_startsOnMeta);
    }
    if (data.containsKey('interval_days')) {
      context.handle(
        _intervalDaysMeta,
        intervalDays.isAcceptableOrUnknown(
          data['interval_days']!,
          _intervalDaysMeta,
        ),
      );
    }
    if (data.containsKey('quota_count')) {
      context.handle(
        _quotaCountMeta,
        quotaCount.isAcceptableOrUnknown(data['quota_count']!, _quotaCountMeta),
      );
    }
    if (data.containsKey('quota_period')) {
      context.handle(
        _quotaPeriodMeta,
        quotaPeriod.isAcceptableOrUnknown(
          data['quota_period']!,
          _quotaPeriodMeta,
        ),
      );
    }
    if (data.containsKey('time_of_day')) {
      context.handle(
        _timeOfDayMeta,
        timeOfDay.isAcceptableOrUnknown(data['time_of_day']!, _timeOfDayMeta),
      );
    }
    if (data.containsKey('is_bare_minimum')) {
      context.handle(
        _isBareMinimumMeta,
        isBareMinimum.isAcceptableOrUnknown(
          data['is_bare_minimum']!,
          _isBareMinimumMeta,
        ),
      );
    }
    if (data.containsKey('active')) {
      context.handle(
        _activeMeta,
        active.isAcceptableOrUnknown(data['active']!, _activeMeta),
      );
    }
    if (data.containsKey('next_due_on')) {
      context.handle(
        _nextDueOnMeta,
        nextDueOn.isAcceptableOrUnknown(data['next_due_on']!, _nextDueOnMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Routine map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Routine(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      tileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tile_id'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      scheduleKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}schedule_kind'],
      )!,
      rrule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rrule'],
      ),
      startsOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}starts_on'],
      )!,
      intervalDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}interval_days'],
      ),
      quotaCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}quota_count'],
      ),
      quotaPeriod: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quota_period'],
      )!,
      timeOfDay: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}time_of_day'],
      ),
      isBareMinimum: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_bare_minimum'],
      )!,
      active: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}active'],
      )!,
      nextDueOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}next_due_on'],
      ),
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $RoutinesTable createAlias(String alias) {
    return $RoutinesTable(attachedDatabase, alias);
  }
}

class Routine extends DataClass implements Insertable<Routine> {
  final String id;
  final String userId;
  final String? tileId;
  final String title;
  final String scheduleKind;
  final String? rrule;
  final String startsOn;
  final int? intervalDays;
  final int? quotaCount;
  final String quotaPeriod;
  final String? timeOfDay;
  final bool isBareMinimum;
  final bool active;
  final String? nextDueOn;
  final DateTime? deletedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  const Routine({
    required this.id,
    required this.userId,
    this.tileId,
    required this.title,
    required this.scheduleKind,
    this.rrule,
    required this.startsOn,
    this.intervalDays,
    this.quotaCount,
    required this.quotaPeriod,
    this.timeOfDay,
    required this.isBareMinimum,
    required this.active,
    this.nextDueOn,
    this.deletedAt,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['user_id'] = Variable<String>(userId);
    if (!nullToAbsent || tileId != null) {
      map['tile_id'] = Variable<String>(tileId);
    }
    map['title'] = Variable<String>(title);
    map['schedule_kind'] = Variable<String>(scheduleKind);
    if (!nullToAbsent || rrule != null) {
      map['rrule'] = Variable<String>(rrule);
    }
    map['starts_on'] = Variable<String>(startsOn);
    if (!nullToAbsent || intervalDays != null) {
      map['interval_days'] = Variable<int>(intervalDays);
    }
    if (!nullToAbsent || quotaCount != null) {
      map['quota_count'] = Variable<int>(quotaCount);
    }
    map['quota_period'] = Variable<String>(quotaPeriod);
    if (!nullToAbsent || timeOfDay != null) {
      map['time_of_day'] = Variable<String>(timeOfDay);
    }
    map['is_bare_minimum'] = Variable<bool>(isBareMinimum);
    map['active'] = Variable<bool>(active);
    if (!nullToAbsent || nextDueOn != null) {
      map['next_due_on'] = Variable<String>(nextDueOn);
    }
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  RoutinesCompanion toCompanion(bool nullToAbsent) {
    return RoutinesCompanion(
      id: Value(id),
      userId: Value(userId),
      tileId: tileId == null && nullToAbsent
          ? const Value.absent()
          : Value(tileId),
      title: Value(title),
      scheduleKind: Value(scheduleKind),
      rrule: rrule == null && nullToAbsent
          ? const Value.absent()
          : Value(rrule),
      startsOn: Value(startsOn),
      intervalDays: intervalDays == null && nullToAbsent
          ? const Value.absent()
          : Value(intervalDays),
      quotaCount: quotaCount == null && nullToAbsent
          ? const Value.absent()
          : Value(quotaCount),
      quotaPeriod: Value(quotaPeriod),
      timeOfDay: timeOfDay == null && nullToAbsent
          ? const Value.absent()
          : Value(timeOfDay),
      isBareMinimum: Value(isBareMinimum),
      active: Value(active),
      nextDueOn: nextDueOn == null && nullToAbsent
          ? const Value.absent()
          : Value(nextDueOn),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory Routine.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Routine(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['user_id']),
      tileId: serializer.fromJson<String?>(json['tile_id']),
      title: serializer.fromJson<String>(json['title']),
      scheduleKind: serializer.fromJson<String>(json['schedule_kind']),
      rrule: serializer.fromJson<String?>(json['rrule']),
      startsOn: serializer.fromJson<String>(json['starts_on']),
      intervalDays: serializer.fromJson<int?>(json['interval_days']),
      quotaCount: serializer.fromJson<int?>(json['quota_count']),
      quotaPeriod: serializer.fromJson<String>(json['quota_period']),
      timeOfDay: serializer.fromJson<String?>(json['time_of_day']),
      isBareMinimum: serializer.fromJson<bool>(json['is_bare_minimum']),
      active: serializer.fromJson<bool>(json['active']),
      nextDueOn: serializer.fromJson<String?>(json['next_due_on']),
      deletedAt: serializer.fromJson<DateTime?>(json['deleted_at']),
      createdAt: serializer.fromJson<DateTime>(json['created_at']),
      updatedAt: serializer.fromJson<DateTime>(json['updated_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'user_id': serializer.toJson<String>(userId),
      'tile_id': serializer.toJson<String?>(tileId),
      'title': serializer.toJson<String>(title),
      'schedule_kind': serializer.toJson<String>(scheduleKind),
      'rrule': serializer.toJson<String?>(rrule),
      'starts_on': serializer.toJson<String>(startsOn),
      'interval_days': serializer.toJson<int?>(intervalDays),
      'quota_count': serializer.toJson<int?>(quotaCount),
      'quota_period': serializer.toJson<String>(quotaPeriod),
      'time_of_day': serializer.toJson<String?>(timeOfDay),
      'is_bare_minimum': serializer.toJson<bool>(isBareMinimum),
      'active': serializer.toJson<bool>(active),
      'next_due_on': serializer.toJson<String?>(nextDueOn),
      'deleted_at': serializer.toJson<DateTime?>(deletedAt),
      'created_at': serializer.toJson<DateTime>(createdAt),
      'updated_at': serializer.toJson<DateTime>(updatedAt),
    };
  }

  Routine copyWith({
    String? id,
    String? userId,
    Value<String?> tileId = const Value.absent(),
    String? title,
    String? scheduleKind,
    Value<String?> rrule = const Value.absent(),
    String? startsOn,
    Value<int?> intervalDays = const Value.absent(),
    Value<int?> quotaCount = const Value.absent(),
    String? quotaPeriod,
    Value<String?> timeOfDay = const Value.absent(),
    bool? isBareMinimum,
    bool? active,
    Value<String?> nextDueOn = const Value.absent(),
    Value<DateTime?> deletedAt = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => Routine(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    tileId: tileId.present ? tileId.value : this.tileId,
    title: title ?? this.title,
    scheduleKind: scheduleKind ?? this.scheduleKind,
    rrule: rrule.present ? rrule.value : this.rrule,
    startsOn: startsOn ?? this.startsOn,
    intervalDays: intervalDays.present ? intervalDays.value : this.intervalDays,
    quotaCount: quotaCount.present ? quotaCount.value : this.quotaCount,
    quotaPeriod: quotaPeriod ?? this.quotaPeriod,
    timeOfDay: timeOfDay.present ? timeOfDay.value : this.timeOfDay,
    isBareMinimum: isBareMinimum ?? this.isBareMinimum,
    active: active ?? this.active,
    nextDueOn: nextDueOn.present ? nextDueOn.value : this.nextDueOn,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Routine copyWithCompanion(RoutinesCompanion data) {
    return Routine(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      tileId: data.tileId.present ? data.tileId.value : this.tileId,
      title: data.title.present ? data.title.value : this.title,
      scheduleKind: data.scheduleKind.present
          ? data.scheduleKind.value
          : this.scheduleKind,
      rrule: data.rrule.present ? data.rrule.value : this.rrule,
      startsOn: data.startsOn.present ? data.startsOn.value : this.startsOn,
      intervalDays: data.intervalDays.present
          ? data.intervalDays.value
          : this.intervalDays,
      quotaCount: data.quotaCount.present
          ? data.quotaCount.value
          : this.quotaCount,
      quotaPeriod: data.quotaPeriod.present
          ? data.quotaPeriod.value
          : this.quotaPeriod,
      timeOfDay: data.timeOfDay.present ? data.timeOfDay.value : this.timeOfDay,
      isBareMinimum: data.isBareMinimum.present
          ? data.isBareMinimum.value
          : this.isBareMinimum,
      active: data.active.present ? data.active.value : this.active,
      nextDueOn: data.nextDueOn.present ? data.nextDueOn.value : this.nextDueOn,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Routine(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('tileId: $tileId, ')
          ..write('title: $title, ')
          ..write('scheduleKind: $scheduleKind, ')
          ..write('rrule: $rrule, ')
          ..write('startsOn: $startsOn, ')
          ..write('intervalDays: $intervalDays, ')
          ..write('quotaCount: $quotaCount, ')
          ..write('quotaPeriod: $quotaPeriod, ')
          ..write('timeOfDay: $timeOfDay, ')
          ..write('isBareMinimum: $isBareMinimum, ')
          ..write('active: $active, ')
          ..write('nextDueOn: $nextDueOn, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    userId,
    tileId,
    title,
    scheduleKind,
    rrule,
    startsOn,
    intervalDays,
    quotaCount,
    quotaPeriod,
    timeOfDay,
    isBareMinimum,
    active,
    nextDueOn,
    deletedAt,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Routine &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.tileId == this.tileId &&
          other.title == this.title &&
          other.scheduleKind == this.scheduleKind &&
          other.rrule == this.rrule &&
          other.startsOn == this.startsOn &&
          other.intervalDays == this.intervalDays &&
          other.quotaCount == this.quotaCount &&
          other.quotaPeriod == this.quotaPeriod &&
          other.timeOfDay == this.timeOfDay &&
          other.isBareMinimum == this.isBareMinimum &&
          other.active == this.active &&
          other.nextDueOn == this.nextDueOn &&
          other.deletedAt == this.deletedAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class RoutinesCompanion extends UpdateCompanion<Routine> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String?> tileId;
  final Value<String> title;
  final Value<String> scheduleKind;
  final Value<String?> rrule;
  final Value<String> startsOn;
  final Value<int?> intervalDays;
  final Value<int?> quotaCount;
  final Value<String> quotaPeriod;
  final Value<String?> timeOfDay;
  final Value<bool> isBareMinimum;
  final Value<bool> active;
  final Value<String?> nextDueOn;
  final Value<DateTime?> deletedAt;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const RoutinesCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.tileId = const Value.absent(),
    this.title = const Value.absent(),
    this.scheduleKind = const Value.absent(),
    this.rrule = const Value.absent(),
    this.startsOn = const Value.absent(),
    this.intervalDays = const Value.absent(),
    this.quotaCount = const Value.absent(),
    this.quotaPeriod = const Value.absent(),
    this.timeOfDay = const Value.absent(),
    this.isBareMinimum = const Value.absent(),
    this.active = const Value.absent(),
    this.nextDueOn = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RoutinesCompanion.insert({
    required String id,
    required String userId,
    this.tileId = const Value.absent(),
    required String title,
    required String scheduleKind,
    this.rrule = const Value.absent(),
    required String startsOn,
    this.intervalDays = const Value.absent(),
    this.quotaCount = const Value.absent(),
    this.quotaPeriod = const Value.absent(),
    this.timeOfDay = const Value.absent(),
    this.isBareMinimum = const Value.absent(),
    this.active = const Value.absent(),
    this.nextDueOn = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       title = Value(title),
       scheduleKind = Value(scheduleKind),
       startsOn = Value(startsOn);
  static Insertable<Routine> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? tileId,
    Expression<String>? title,
    Expression<String>? scheduleKind,
    Expression<String>? rrule,
    Expression<String>? startsOn,
    Expression<int>? intervalDays,
    Expression<int>? quotaCount,
    Expression<String>? quotaPeriod,
    Expression<String>? timeOfDay,
    Expression<bool>? isBareMinimum,
    Expression<bool>? active,
    Expression<String>? nextDueOn,
    Expression<DateTime>? deletedAt,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (tileId != null) 'tile_id': tileId,
      if (title != null) 'title': title,
      if (scheduleKind != null) 'schedule_kind': scheduleKind,
      if (rrule != null) 'rrule': rrule,
      if (startsOn != null) 'starts_on': startsOn,
      if (intervalDays != null) 'interval_days': intervalDays,
      if (quotaCount != null) 'quota_count': quotaCount,
      if (quotaPeriod != null) 'quota_period': quotaPeriod,
      if (timeOfDay != null) 'time_of_day': timeOfDay,
      if (isBareMinimum != null) 'is_bare_minimum': isBareMinimum,
      if (active != null) 'active': active,
      if (nextDueOn != null) 'next_due_on': nextDueOn,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RoutinesCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String?>? tileId,
    Value<String>? title,
    Value<String>? scheduleKind,
    Value<String?>? rrule,
    Value<String>? startsOn,
    Value<int?>? intervalDays,
    Value<int?>? quotaCount,
    Value<String>? quotaPeriod,
    Value<String?>? timeOfDay,
    Value<bool>? isBareMinimum,
    Value<bool>? active,
    Value<String?>? nextDueOn,
    Value<DateTime?>? deletedAt,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return RoutinesCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      tileId: tileId ?? this.tileId,
      title: title ?? this.title,
      scheduleKind: scheduleKind ?? this.scheduleKind,
      rrule: rrule ?? this.rrule,
      startsOn: startsOn ?? this.startsOn,
      intervalDays: intervalDays ?? this.intervalDays,
      quotaCount: quotaCount ?? this.quotaCount,
      quotaPeriod: quotaPeriod ?? this.quotaPeriod,
      timeOfDay: timeOfDay ?? this.timeOfDay,
      isBareMinimum: isBareMinimum ?? this.isBareMinimum,
      active: active ?? this.active,
      nextDueOn: nextDueOn ?? this.nextDueOn,
      deletedAt: deletedAt ?? this.deletedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (tileId.present) {
      map['tile_id'] = Variable<String>(tileId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (scheduleKind.present) {
      map['schedule_kind'] = Variable<String>(scheduleKind.value);
    }
    if (rrule.present) {
      map['rrule'] = Variable<String>(rrule.value);
    }
    if (startsOn.present) {
      map['starts_on'] = Variable<String>(startsOn.value);
    }
    if (intervalDays.present) {
      map['interval_days'] = Variable<int>(intervalDays.value);
    }
    if (quotaCount.present) {
      map['quota_count'] = Variable<int>(quotaCount.value);
    }
    if (quotaPeriod.present) {
      map['quota_period'] = Variable<String>(quotaPeriod.value);
    }
    if (timeOfDay.present) {
      map['time_of_day'] = Variable<String>(timeOfDay.value);
    }
    if (isBareMinimum.present) {
      map['is_bare_minimum'] = Variable<bool>(isBareMinimum.value);
    }
    if (active.present) {
      map['active'] = Variable<bool>(active.value);
    }
    if (nextDueOn.present) {
      map['next_due_on'] = Variable<String>(nextDueOn.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RoutinesCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('tileId: $tileId, ')
          ..write('title: $title, ')
          ..write('scheduleKind: $scheduleKind, ')
          ..write('rrule: $rrule, ')
          ..write('startsOn: $startsOn, ')
          ..write('intervalDays: $intervalDays, ')
          ..write('quotaCount: $quotaCount, ')
          ..write('quotaPeriod: $quotaPeriod, ')
          ..write('timeOfDay: $timeOfDay, ')
          ..write('isBareMinimum: $isBareMinimum, ')
          ..write('active: $active, ')
          ..write('nextDueOn: $nextDueOn, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RoutineLogsTable extends RoutineLogs
    with TableInfo<$RoutineLogsTable, RoutineLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RoutineLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _routineIdMeta = const VerificationMeta(
    'routineId',
  );
  @override
  late final GeneratedColumn<String> routineId = GeneratedColumn<String>(
    'routine_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _doneOnMeta = const VerificationMeta('doneOn');
  @override
  late final GeneratedColumn<String> doneOn = GeneratedColumn<String>(
    'done_on',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _doneAtMeta = const VerificationMeta('doneAt');
  @override
  late final GeneratedColumn<DateTime> doneAt = GeneratedColumn<DateTime>(
    'done_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [id, userId, routineId, doneOn, doneAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'routine_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<RoutineLog> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('routine_id')) {
      context.handle(
        _routineIdMeta,
        routineId.isAcceptableOrUnknown(data['routine_id']!, _routineIdMeta),
      );
    } else if (isInserting) {
      context.missing(_routineIdMeta);
    }
    if (data.containsKey('done_on')) {
      context.handle(
        _doneOnMeta,
        doneOn.isAcceptableOrUnknown(data['done_on']!, _doneOnMeta),
      );
    } else if (isInserting) {
      context.missing(_doneOnMeta);
    }
    if (data.containsKey('done_at')) {
      context.handle(
        _doneAtMeta,
        doneAt.isAcceptableOrUnknown(data['done_at']!, _doneAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {routineId, doneOn},
  ];
  @override
  RoutineLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RoutineLog(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      routineId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}routine_id'],
      )!,
      doneOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}done_on'],
      )!,
      doneAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}done_at'],
      )!,
    );
  }

  @override
  $RoutineLogsTable createAlias(String alias) {
    return $RoutineLogsTable(attachedDatabase, alias);
  }
}

class RoutineLog extends DataClass implements Insertable<RoutineLog> {
  final String id;
  final String userId;
  final String routineId;
  final String doneOn;
  final DateTime doneAt;
  const RoutineLog({
    required this.id,
    required this.userId,
    required this.routineId,
    required this.doneOn,
    required this.doneAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['user_id'] = Variable<String>(userId);
    map['routine_id'] = Variable<String>(routineId);
    map['done_on'] = Variable<String>(doneOn);
    map['done_at'] = Variable<DateTime>(doneAt);
    return map;
  }

  RoutineLogsCompanion toCompanion(bool nullToAbsent) {
    return RoutineLogsCompanion(
      id: Value(id),
      userId: Value(userId),
      routineId: Value(routineId),
      doneOn: Value(doneOn),
      doneAt: Value(doneAt),
    );
  }

  factory RoutineLog.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RoutineLog(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['user_id']),
      routineId: serializer.fromJson<String>(json['routine_id']),
      doneOn: serializer.fromJson<String>(json['done_on']),
      doneAt: serializer.fromJson<DateTime>(json['done_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'user_id': serializer.toJson<String>(userId),
      'routine_id': serializer.toJson<String>(routineId),
      'done_on': serializer.toJson<String>(doneOn),
      'done_at': serializer.toJson<DateTime>(doneAt),
    };
  }

  RoutineLog copyWith({
    String? id,
    String? userId,
    String? routineId,
    String? doneOn,
    DateTime? doneAt,
  }) => RoutineLog(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    routineId: routineId ?? this.routineId,
    doneOn: doneOn ?? this.doneOn,
    doneAt: doneAt ?? this.doneAt,
  );
  RoutineLog copyWithCompanion(RoutineLogsCompanion data) {
    return RoutineLog(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      routineId: data.routineId.present ? data.routineId.value : this.routineId,
      doneOn: data.doneOn.present ? data.doneOn.value : this.doneOn,
      doneAt: data.doneAt.present ? data.doneAt.value : this.doneAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RoutineLog(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('routineId: $routineId, ')
          ..write('doneOn: $doneOn, ')
          ..write('doneAt: $doneAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, userId, routineId, doneOn, doneAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RoutineLog &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.routineId == this.routineId &&
          other.doneOn == this.doneOn &&
          other.doneAt == this.doneAt);
}

class RoutineLogsCompanion extends UpdateCompanion<RoutineLog> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> routineId;
  final Value<String> doneOn;
  final Value<DateTime> doneAt;
  final Value<int> rowid;
  const RoutineLogsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.routineId = const Value.absent(),
    this.doneOn = const Value.absent(),
    this.doneAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RoutineLogsCompanion.insert({
    required String id,
    required String userId,
    required String routineId,
    required String doneOn,
    this.doneAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       routineId = Value(routineId),
       doneOn = Value(doneOn);
  static Insertable<RoutineLog> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? routineId,
    Expression<String>? doneOn,
    Expression<DateTime>? doneAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (routineId != null) 'routine_id': routineId,
      if (doneOn != null) 'done_on': doneOn,
      if (doneAt != null) 'done_at': doneAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RoutineLogsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? routineId,
    Value<String>? doneOn,
    Value<DateTime>? doneAt,
    Value<int>? rowid,
  }) {
    return RoutineLogsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      routineId: routineId ?? this.routineId,
      doneOn: doneOn ?? this.doneOn,
      doneAt: doneAt ?? this.doneAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (routineId.present) {
      map['routine_id'] = Variable<String>(routineId.value);
    }
    if (doneOn.present) {
      map['done_on'] = Variable<String>(doneOn.value);
    }
    if (doneAt.present) {
      map['done_at'] = Variable<DateTime>(doneAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RoutineLogsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('routineId: $routineId, ')
          ..write('doneOn: $doneOn, ')
          ..write('doneAt: $doneAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EventsTable extends Events with TableInfo<$EventsTable, Event> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tileIdMeta = const VerificationMeta('tileId');
  @override
  late final GeneratedColumn<String> tileId = GeneratedColumn<String>(
    'tile_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timeMeta = const VerificationMeta('time');
  @override
  late final GeneratedColumn<String> time = GeneratedColumn<String>(
    'time',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _yearlyMeta = const VerificationMeta('yearly');
  @override
  late final GeneratedColumn<bool> yearly = GeneratedColumn<bool>(
    'yearly',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("yearly" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _remindDaysBeforeMeta = const VerificationMeta(
    'remindDaysBefore',
  );
  @override
  late final GeneratedColumn<String> remindDaysBefore = GeneratedColumn<String>(
    'remind_days_before',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[7,1,0]'),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    tileId,
    title,
    date,
    time,
    yearly,
    remindDaysBefore,
    deletedAt,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'events';
  @override
  VerificationContext validateIntegrity(
    Insertable<Event> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('tile_id')) {
      context.handle(
        _tileIdMeta,
        tileId.isAcceptableOrUnknown(data['tile_id']!, _tileIdMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('time')) {
      context.handle(
        _timeMeta,
        time.isAcceptableOrUnknown(data['time']!, _timeMeta),
      );
    }
    if (data.containsKey('yearly')) {
      context.handle(
        _yearlyMeta,
        yearly.isAcceptableOrUnknown(data['yearly']!, _yearlyMeta),
      );
    }
    if (data.containsKey('remind_days_before')) {
      context.handle(
        _remindDaysBeforeMeta,
        remindDaysBefore.isAcceptableOrUnknown(
          data['remind_days_before']!,
          _remindDaysBeforeMeta,
        ),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Event map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Event(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      tileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tile_id'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      time: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}time'],
      ),
      yearly: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}yearly'],
      )!,
      remindDaysBefore: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remind_days_before'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $EventsTable createAlias(String alias) {
    return $EventsTable(attachedDatabase, alias);
  }
}

class Event extends DataClass implements Insertable<Event> {
  final String id;
  final String userId;
  final String? tileId;
  final String title;
  final String date;
  final String? time;
  final bool yearly;
  final String remindDaysBefore;
  final DateTime? deletedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  const Event({
    required this.id,
    required this.userId,
    this.tileId,
    required this.title,
    required this.date,
    this.time,
    required this.yearly,
    required this.remindDaysBefore,
    this.deletedAt,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['user_id'] = Variable<String>(userId);
    if (!nullToAbsent || tileId != null) {
      map['tile_id'] = Variable<String>(tileId);
    }
    map['title'] = Variable<String>(title);
    map['date'] = Variable<String>(date);
    if (!nullToAbsent || time != null) {
      map['time'] = Variable<String>(time);
    }
    map['yearly'] = Variable<bool>(yearly);
    map['remind_days_before'] = Variable<String>(remindDaysBefore);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  EventsCompanion toCompanion(bool nullToAbsent) {
    return EventsCompanion(
      id: Value(id),
      userId: Value(userId),
      tileId: tileId == null && nullToAbsent
          ? const Value.absent()
          : Value(tileId),
      title: Value(title),
      date: Value(date),
      time: time == null && nullToAbsent ? const Value.absent() : Value(time),
      yearly: Value(yearly),
      remindDaysBefore: Value(remindDaysBefore),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory Event.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Event(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['user_id']),
      tileId: serializer.fromJson<String?>(json['tile_id']),
      title: serializer.fromJson<String>(json['title']),
      date: serializer.fromJson<String>(json['date']),
      time: serializer.fromJson<String?>(json['time']),
      yearly: serializer.fromJson<bool>(json['yearly']),
      remindDaysBefore: serializer.fromJson<String>(json['remind_days_before']),
      deletedAt: serializer.fromJson<DateTime?>(json['deleted_at']),
      createdAt: serializer.fromJson<DateTime>(json['created_at']),
      updatedAt: serializer.fromJson<DateTime>(json['updated_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'user_id': serializer.toJson<String>(userId),
      'tile_id': serializer.toJson<String?>(tileId),
      'title': serializer.toJson<String>(title),
      'date': serializer.toJson<String>(date),
      'time': serializer.toJson<String?>(time),
      'yearly': serializer.toJson<bool>(yearly),
      'remind_days_before': serializer.toJson<String>(remindDaysBefore),
      'deleted_at': serializer.toJson<DateTime?>(deletedAt),
      'created_at': serializer.toJson<DateTime>(createdAt),
      'updated_at': serializer.toJson<DateTime>(updatedAt),
    };
  }

  Event copyWith({
    String? id,
    String? userId,
    Value<String?> tileId = const Value.absent(),
    String? title,
    String? date,
    Value<String?> time = const Value.absent(),
    bool? yearly,
    String? remindDaysBefore,
    Value<DateTime?> deletedAt = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => Event(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    tileId: tileId.present ? tileId.value : this.tileId,
    title: title ?? this.title,
    date: date ?? this.date,
    time: time.present ? time.value : this.time,
    yearly: yearly ?? this.yearly,
    remindDaysBefore: remindDaysBefore ?? this.remindDaysBefore,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Event copyWithCompanion(EventsCompanion data) {
    return Event(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      tileId: data.tileId.present ? data.tileId.value : this.tileId,
      title: data.title.present ? data.title.value : this.title,
      date: data.date.present ? data.date.value : this.date,
      time: data.time.present ? data.time.value : this.time,
      yearly: data.yearly.present ? data.yearly.value : this.yearly,
      remindDaysBefore: data.remindDaysBefore.present
          ? data.remindDaysBefore.value
          : this.remindDaysBefore,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Event(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('tileId: $tileId, ')
          ..write('title: $title, ')
          ..write('date: $date, ')
          ..write('time: $time, ')
          ..write('yearly: $yearly, ')
          ..write('remindDaysBefore: $remindDaysBefore, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    userId,
    tileId,
    title,
    date,
    time,
    yearly,
    remindDaysBefore,
    deletedAt,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Event &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.tileId == this.tileId &&
          other.title == this.title &&
          other.date == this.date &&
          other.time == this.time &&
          other.yearly == this.yearly &&
          other.remindDaysBefore == this.remindDaysBefore &&
          other.deletedAt == this.deletedAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class EventsCompanion extends UpdateCompanion<Event> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String?> tileId;
  final Value<String> title;
  final Value<String> date;
  final Value<String?> time;
  final Value<bool> yearly;
  final Value<String> remindDaysBefore;
  final Value<DateTime?> deletedAt;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const EventsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.tileId = const Value.absent(),
    this.title = const Value.absent(),
    this.date = const Value.absent(),
    this.time = const Value.absent(),
    this.yearly = const Value.absent(),
    this.remindDaysBefore = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EventsCompanion.insert({
    required String id,
    required String userId,
    this.tileId = const Value.absent(),
    required String title,
    required String date,
    this.time = const Value.absent(),
    this.yearly = const Value.absent(),
    this.remindDaysBefore = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       title = Value(title),
       date = Value(date);
  static Insertable<Event> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? tileId,
    Expression<String>? title,
    Expression<String>? date,
    Expression<String>? time,
    Expression<bool>? yearly,
    Expression<String>? remindDaysBefore,
    Expression<DateTime>? deletedAt,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (tileId != null) 'tile_id': tileId,
      if (title != null) 'title': title,
      if (date != null) 'date': date,
      if (time != null) 'time': time,
      if (yearly != null) 'yearly': yearly,
      if (remindDaysBefore != null) 'remind_days_before': remindDaysBefore,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EventsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String?>? tileId,
    Value<String>? title,
    Value<String>? date,
    Value<String?>? time,
    Value<bool>? yearly,
    Value<String>? remindDaysBefore,
    Value<DateTime?>? deletedAt,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return EventsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      tileId: tileId ?? this.tileId,
      title: title ?? this.title,
      date: date ?? this.date,
      time: time ?? this.time,
      yearly: yearly ?? this.yearly,
      remindDaysBefore: remindDaysBefore ?? this.remindDaysBefore,
      deletedAt: deletedAt ?? this.deletedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (tileId.present) {
      map['tile_id'] = Variable<String>(tileId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (time.present) {
      map['time'] = Variable<String>(time.value);
    }
    if (yearly.present) {
      map['yearly'] = Variable<bool>(yearly.value);
    }
    if (remindDaysBefore.present) {
      map['remind_days_before'] = Variable<String>(remindDaysBefore.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EventsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('tileId: $tileId, ')
          ..write('title: $title, ')
          ..write('date: $date, ')
          ..write('time: $time, ')
          ..write('yearly: $yearly, ')
          ..write('remindDaysBefore: $remindDaysBefore, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MetricsTable extends Metrics with TableInfo<$MetricsTable, Metric> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MetricsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unitMeta = const VerificationMeta('unit');
  @override
  late final GeneratedColumn<String> unit = GeneratedColumn<String>(
    'unit',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _showForecastMeta = const VerificationMeta(
    'showForecast',
  );
  @override
  late final GeneratedColumn<bool> showForecast = GeneratedColumn<bool>(
    'show_forecast',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("show_forecast" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    key,
    label,
    unit,
    showForecast,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'metrics';
  @override
  VerificationContext validateIntegrity(
    Insertable<Metric> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    } else if (isInserting) {
      context.missing(_labelMeta);
    }
    if (data.containsKey('unit')) {
      context.handle(
        _unitMeta,
        unit.isAcceptableOrUnknown(data['unit']!, _unitMeta),
      );
    }
    if (data.containsKey('show_forecast')) {
      context.handle(
        _showForecastMeta,
        showForecast.isAcceptableOrUnknown(
          data['show_forecast']!,
          _showForecastMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Metric map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Metric(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
      )!,
      unit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit'],
      ),
      showForecast: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}show_forecast'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $MetricsTable createAlias(String alias) {
    return $MetricsTable(attachedDatabase, alias);
  }
}

class Metric extends DataClass implements Insertable<Metric> {
  final String id;
  final String userId;
  final String key;
  final String label;
  final String? unit;
  final bool showForecast;
  final DateTime updatedAt;
  const Metric({
    required this.id,
    required this.userId,
    required this.key,
    required this.label,
    this.unit,
    required this.showForecast,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['user_id'] = Variable<String>(userId);
    map['key'] = Variable<String>(key);
    map['label'] = Variable<String>(label);
    if (!nullToAbsent || unit != null) {
      map['unit'] = Variable<String>(unit);
    }
    map['show_forecast'] = Variable<bool>(showForecast);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  MetricsCompanion toCompanion(bool nullToAbsent) {
    return MetricsCompanion(
      id: Value(id),
      userId: Value(userId),
      key: Value(key),
      label: Value(label),
      unit: unit == null && nullToAbsent ? const Value.absent() : Value(unit),
      showForecast: Value(showForecast),
      updatedAt: Value(updatedAt),
    );
  }

  factory Metric.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Metric(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['user_id']),
      key: serializer.fromJson<String>(json['key']),
      label: serializer.fromJson<String>(json['label']),
      unit: serializer.fromJson<String?>(json['unit']),
      showForecast: serializer.fromJson<bool>(json['show_forecast']),
      updatedAt: serializer.fromJson<DateTime>(json['updated_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'user_id': serializer.toJson<String>(userId),
      'key': serializer.toJson<String>(key),
      'label': serializer.toJson<String>(label),
      'unit': serializer.toJson<String?>(unit),
      'show_forecast': serializer.toJson<bool>(showForecast),
      'updated_at': serializer.toJson<DateTime>(updatedAt),
    };
  }

  Metric copyWith({
    String? id,
    String? userId,
    String? key,
    String? label,
    Value<String?> unit = const Value.absent(),
    bool? showForecast,
    DateTime? updatedAt,
  }) => Metric(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    key: key ?? this.key,
    label: label ?? this.label,
    unit: unit.present ? unit.value : this.unit,
    showForecast: showForecast ?? this.showForecast,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Metric copyWithCompanion(MetricsCompanion data) {
    return Metric(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      key: data.key.present ? data.key.value : this.key,
      label: data.label.present ? data.label.value : this.label,
      unit: data.unit.present ? data.unit.value : this.unit,
      showForecast: data.showForecast.present
          ? data.showForecast.value
          : this.showForecast,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Metric(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('key: $key, ')
          ..write('label: $label, ')
          ..write('unit: $unit, ')
          ..write('showForecast: $showForecast, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, userId, key, label, unit, showForecast, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Metric &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.key == this.key &&
          other.label == this.label &&
          other.unit == this.unit &&
          other.showForecast == this.showForecast &&
          other.updatedAt == this.updatedAt);
}

class MetricsCompanion extends UpdateCompanion<Metric> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> key;
  final Value<String> label;
  final Value<String?> unit;
  final Value<bool> showForecast;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const MetricsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.key = const Value.absent(),
    this.label = const Value.absent(),
    this.unit = const Value.absent(),
    this.showForecast = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MetricsCompanion.insert({
    required String id,
    required String userId,
    required String key,
    required String label,
    this.unit = const Value.absent(),
    this.showForecast = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       key = Value(key),
       label = Value(label);
  static Insertable<Metric> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? key,
    Expression<String>? label,
    Expression<String>? unit,
    Expression<bool>? showForecast,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (key != null) 'key': key,
      if (label != null) 'label': label,
      if (unit != null) 'unit': unit,
      if (showForecast != null) 'show_forecast': showForecast,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MetricsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? key,
    Value<String>? label,
    Value<String?>? unit,
    Value<bool>? showForecast,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return MetricsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      key: key ?? this.key,
      label: label ?? this.label,
      unit: unit ?? this.unit,
      showForecast: showForecast ?? this.showForecast,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (unit.present) {
      map['unit'] = Variable<String>(unit.value);
    }
    if (showForecast.present) {
      map['show_forecast'] = Variable<bool>(showForecast.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MetricsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('key: $key, ')
          ..write('label: $label, ')
          ..write('unit: $unit, ')
          ..write('showForecast: $showForecast, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MetricEntriesTable extends MetricEntries
    with TableInfo<$MetricEntriesTable, MetricEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MetricEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _metricIdMeta = const VerificationMeta(
    'metricId',
  );
  @override
  late final GeneratedColumn<String> metricId = GeneratedColumn<String>(
    'metric_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<double> value = GeneratedColumn<double>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _metaMeta = const VerificationMeta('meta');
  @override
  late final GeneratedColumn<String> meta = GeneratedColumn<String>(
    'meta',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _recordedAtMeta = const VerificationMeta(
    'recordedAt',
  );
  @override
  late final GeneratedColumn<DateTime> recordedAt = GeneratedColumn<DateTime>(
    'recorded_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    metricId,
    value,
    meta,
    recordedAt,
    deletedAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'metric_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<MetricEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('metric_id')) {
      context.handle(
        _metricIdMeta,
        metricId.isAcceptableOrUnknown(data['metric_id']!, _metricIdMeta),
      );
    } else if (isInserting) {
      context.missing(_metricIdMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    if (data.containsKey('meta')) {
      context.handle(
        _metaMeta,
        meta.isAcceptableOrUnknown(data['meta']!, _metaMeta),
      );
    }
    if (data.containsKey('recorded_at')) {
      context.handle(
        _recordedAtMeta,
        recordedAt.isAcceptableOrUnknown(data['recorded_at']!, _recordedAtMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MetricEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MetricEntry(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      metricId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}metric_id'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}value'],
      )!,
      meta: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}meta'],
      ),
      recordedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}recorded_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $MetricEntriesTable createAlias(String alias) {
    return $MetricEntriesTable(attachedDatabase, alias);
  }
}

class MetricEntry extends DataClass implements Insertable<MetricEntry> {
  final String id;
  final String userId;
  final String metricId;
  final double value;
  final String? meta;
  final DateTime recordedAt;
  final DateTime? deletedAt;
  final DateTime updatedAt;
  const MetricEntry({
    required this.id,
    required this.userId,
    required this.metricId,
    required this.value,
    this.meta,
    required this.recordedAt,
    this.deletedAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['user_id'] = Variable<String>(userId);
    map['metric_id'] = Variable<String>(metricId);
    map['value'] = Variable<double>(value);
    if (!nullToAbsent || meta != null) {
      map['meta'] = Variable<String>(meta);
    }
    map['recorded_at'] = Variable<DateTime>(recordedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  MetricEntriesCompanion toCompanion(bool nullToAbsent) {
    return MetricEntriesCompanion(
      id: Value(id),
      userId: Value(userId),
      metricId: Value(metricId),
      value: Value(value),
      meta: meta == null && nullToAbsent ? const Value.absent() : Value(meta),
      recordedAt: Value(recordedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory MetricEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MetricEntry(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['user_id']),
      metricId: serializer.fromJson<String>(json['metric_id']),
      value: serializer.fromJson<double>(json['value']),
      meta: serializer.fromJson<String?>(json['meta']),
      recordedAt: serializer.fromJson<DateTime>(json['recorded_at']),
      deletedAt: serializer.fromJson<DateTime?>(json['deleted_at']),
      updatedAt: serializer.fromJson<DateTime>(json['updated_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'user_id': serializer.toJson<String>(userId),
      'metric_id': serializer.toJson<String>(metricId),
      'value': serializer.toJson<double>(value),
      'meta': serializer.toJson<String?>(meta),
      'recorded_at': serializer.toJson<DateTime>(recordedAt),
      'deleted_at': serializer.toJson<DateTime?>(deletedAt),
      'updated_at': serializer.toJson<DateTime>(updatedAt),
    };
  }

  MetricEntry copyWith({
    String? id,
    String? userId,
    String? metricId,
    double? value,
    Value<String?> meta = const Value.absent(),
    DateTime? recordedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    DateTime? updatedAt,
  }) => MetricEntry(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    metricId: metricId ?? this.metricId,
    value: value ?? this.value,
    meta: meta.present ? meta.value : this.meta,
    recordedAt: recordedAt ?? this.recordedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  MetricEntry copyWithCompanion(MetricEntriesCompanion data) {
    return MetricEntry(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      metricId: data.metricId.present ? data.metricId.value : this.metricId,
      value: data.value.present ? data.value.value : this.value,
      meta: data.meta.present ? data.meta.value : this.meta,
      recordedAt: data.recordedAt.present
          ? data.recordedAt.value
          : this.recordedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MetricEntry(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('metricId: $metricId, ')
          ..write('value: $value, ')
          ..write('meta: $meta, ')
          ..write('recordedAt: $recordedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    userId,
    metricId,
    value,
    meta,
    recordedAt,
    deletedAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MetricEntry &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.metricId == this.metricId &&
          other.value == this.value &&
          other.meta == this.meta &&
          other.recordedAt == this.recordedAt &&
          other.deletedAt == this.deletedAt &&
          other.updatedAt == this.updatedAt);
}

class MetricEntriesCompanion extends UpdateCompanion<MetricEntry> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> metricId;
  final Value<double> value;
  final Value<String?> meta;
  final Value<DateTime> recordedAt;
  final Value<DateTime?> deletedAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const MetricEntriesCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.metricId = const Value.absent(),
    this.value = const Value.absent(),
    this.meta = const Value.absent(),
    this.recordedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MetricEntriesCompanion.insert({
    required String id,
    required String userId,
    required String metricId,
    required double value,
    this.meta = const Value.absent(),
    this.recordedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       metricId = Value(metricId),
       value = Value(value);
  static Insertable<MetricEntry> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? metricId,
    Expression<double>? value,
    Expression<String>? meta,
    Expression<DateTime>? recordedAt,
    Expression<DateTime>? deletedAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (metricId != null) 'metric_id': metricId,
      if (value != null) 'value': value,
      if (meta != null) 'meta': meta,
      if (recordedAt != null) 'recorded_at': recordedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MetricEntriesCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? metricId,
    Value<double>? value,
    Value<String?>? meta,
    Value<DateTime>? recordedAt,
    Value<DateTime?>? deletedAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return MetricEntriesCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      metricId: metricId ?? this.metricId,
      value: value ?? this.value,
      meta: meta ?? this.meta,
      recordedAt: recordedAt ?? this.recordedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (metricId.present) {
      map['metric_id'] = Variable<String>(metricId.value);
    }
    if (value.present) {
      map['value'] = Variable<double>(value.value);
    }
    if (meta.present) {
      map['meta'] = Variable<String>(meta.value);
    }
    if (recordedAt.present) {
      map['recorded_at'] = Variable<DateTime>(recordedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MetricEntriesCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('metricId: $metricId, ')
          ..write('value: $value, ')
          ..write('meta: $meta, ')
          ..write('recordedAt: $recordedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PantryItemsTable extends PantryItems
    with TableInfo<$PantryItemsTable, PantryItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PantryItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _quantityMeta = const VerificationMeta(
    'quantity',
  );
  @override
  late final GeneratedColumn<String> quantity = GeneratedColumn<String>(
    'quantity',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _timesAddedMeta = const VerificationMeta(
    'timesAdded',
  );
  @override
  late final GeneratedColumn<int> timesAdded = GeneratedColumn<int>(
    'times_added',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _estimatedGoneAtMeta = const VerificationMeta(
    'estimatedGoneAt',
  );
  @override
  late final GeneratedColumn<DateTime> estimatedGoneAt =
      GeneratedColumn<DateTime>(
        'estimated_gone_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('in_stock'),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    name,
    category,
    quantity,
    timesAdded,
    addedAt,
    estimatedGoneAt,
    status,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pantry_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<PantryItem> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    }
    if (data.containsKey('quantity')) {
      context.handle(
        _quantityMeta,
        quantity.isAcceptableOrUnknown(data['quantity']!, _quantityMeta),
      );
    }
    if (data.containsKey('times_added')) {
      context.handle(
        _timesAddedMeta,
        timesAdded.isAcceptableOrUnknown(data['times_added']!, _timesAddedMeta),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    }
    if (data.containsKey('estimated_gone_at')) {
      context.handle(
        _estimatedGoneAtMeta,
        estimatedGoneAt.isAcceptableOrUnknown(
          data['estimated_gone_at']!,
          _estimatedGoneAtMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PantryItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PantryItem(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      ),
      quantity: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quantity'],
      ),
      timesAdded: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}times_added'],
      )!,
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
      estimatedGoneAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}estimated_gone_at'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PantryItemsTable createAlias(String alias) {
    return $PantryItemsTable(attachedDatabase, alias);
  }
}

class PantryItem extends DataClass implements Insertable<PantryItem> {
  final String id;
  final String userId;
  final String name;
  final String? category;
  final String? quantity;
  final int timesAdded;
  final DateTime addedAt;
  final DateTime? estimatedGoneAt;
  final String status;
  final DateTime updatedAt;
  const PantryItem({
    required this.id,
    required this.userId,
    required this.name,
    this.category,
    this.quantity,
    required this.timesAdded,
    required this.addedAt,
    this.estimatedGoneAt,
    required this.status,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['user_id'] = Variable<String>(userId);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || category != null) {
      map['category'] = Variable<String>(category);
    }
    if (!nullToAbsent || quantity != null) {
      map['quantity'] = Variable<String>(quantity);
    }
    map['times_added'] = Variable<int>(timesAdded);
    map['added_at'] = Variable<DateTime>(addedAt);
    if (!nullToAbsent || estimatedGoneAt != null) {
      map['estimated_gone_at'] = Variable<DateTime>(estimatedGoneAt);
    }
    map['status'] = Variable<String>(status);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  PantryItemsCompanion toCompanion(bool nullToAbsent) {
    return PantryItemsCompanion(
      id: Value(id),
      userId: Value(userId),
      name: Value(name),
      category: category == null && nullToAbsent
          ? const Value.absent()
          : Value(category),
      quantity: quantity == null && nullToAbsent
          ? const Value.absent()
          : Value(quantity),
      timesAdded: Value(timesAdded),
      addedAt: Value(addedAt),
      estimatedGoneAt: estimatedGoneAt == null && nullToAbsent
          ? const Value.absent()
          : Value(estimatedGoneAt),
      status: Value(status),
      updatedAt: Value(updatedAt),
    );
  }

  factory PantryItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PantryItem(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['user_id']),
      name: serializer.fromJson<String>(json['name']),
      category: serializer.fromJson<String?>(json['category']),
      quantity: serializer.fromJson<String?>(json['quantity']),
      timesAdded: serializer.fromJson<int>(json['times_added']),
      addedAt: serializer.fromJson<DateTime>(json['added_at']),
      estimatedGoneAt: serializer.fromJson<DateTime?>(
        json['estimated_gone_at'],
      ),
      status: serializer.fromJson<String>(json['status']),
      updatedAt: serializer.fromJson<DateTime>(json['updated_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'user_id': serializer.toJson<String>(userId),
      'name': serializer.toJson<String>(name),
      'category': serializer.toJson<String?>(category),
      'quantity': serializer.toJson<String?>(quantity),
      'times_added': serializer.toJson<int>(timesAdded),
      'added_at': serializer.toJson<DateTime>(addedAt),
      'estimated_gone_at': serializer.toJson<DateTime?>(estimatedGoneAt),
      'status': serializer.toJson<String>(status),
      'updated_at': serializer.toJson<DateTime>(updatedAt),
    };
  }

  PantryItem copyWith({
    String? id,
    String? userId,
    String? name,
    Value<String?> category = const Value.absent(),
    Value<String?> quantity = const Value.absent(),
    int? timesAdded,
    DateTime? addedAt,
    Value<DateTime?> estimatedGoneAt = const Value.absent(),
    String? status,
    DateTime? updatedAt,
  }) => PantryItem(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    name: name ?? this.name,
    category: category.present ? category.value : this.category,
    quantity: quantity.present ? quantity.value : this.quantity,
    timesAdded: timesAdded ?? this.timesAdded,
    addedAt: addedAt ?? this.addedAt,
    estimatedGoneAt: estimatedGoneAt.present
        ? estimatedGoneAt.value
        : this.estimatedGoneAt,
    status: status ?? this.status,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PantryItem copyWithCompanion(PantryItemsCompanion data) {
    return PantryItem(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      name: data.name.present ? data.name.value : this.name,
      category: data.category.present ? data.category.value : this.category,
      quantity: data.quantity.present ? data.quantity.value : this.quantity,
      timesAdded: data.timesAdded.present
          ? data.timesAdded.value
          : this.timesAdded,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
      estimatedGoneAt: data.estimatedGoneAt.present
          ? data.estimatedGoneAt.value
          : this.estimatedGoneAt,
      status: data.status.present ? data.status.value : this.status,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PantryItem(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('name: $name, ')
          ..write('category: $category, ')
          ..write('quantity: $quantity, ')
          ..write('timesAdded: $timesAdded, ')
          ..write('addedAt: $addedAt, ')
          ..write('estimatedGoneAt: $estimatedGoneAt, ')
          ..write('status: $status, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    userId,
    name,
    category,
    quantity,
    timesAdded,
    addedAt,
    estimatedGoneAt,
    status,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PantryItem &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.name == this.name &&
          other.category == this.category &&
          other.quantity == this.quantity &&
          other.timesAdded == this.timesAdded &&
          other.addedAt == this.addedAt &&
          other.estimatedGoneAt == this.estimatedGoneAt &&
          other.status == this.status &&
          other.updatedAt == this.updatedAt);
}

class PantryItemsCompanion extends UpdateCompanion<PantryItem> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> name;
  final Value<String?> category;
  final Value<String?> quantity;
  final Value<int> timesAdded;
  final Value<DateTime> addedAt;
  final Value<DateTime?> estimatedGoneAt;
  final Value<String> status;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const PantryItemsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.name = const Value.absent(),
    this.category = const Value.absent(),
    this.quantity = const Value.absent(),
    this.timesAdded = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.estimatedGoneAt = const Value.absent(),
    this.status = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PantryItemsCompanion.insert({
    required String id,
    required String userId,
    required String name,
    this.category = const Value.absent(),
    this.quantity = const Value.absent(),
    this.timesAdded = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.estimatedGoneAt = const Value.absent(),
    this.status = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       name = Value(name);
  static Insertable<PantryItem> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? name,
    Expression<String>? category,
    Expression<String>? quantity,
    Expression<int>? timesAdded,
    Expression<DateTime>? addedAt,
    Expression<DateTime>? estimatedGoneAt,
    Expression<String>? status,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (name != null) 'name': name,
      if (category != null) 'category': category,
      if (quantity != null) 'quantity': quantity,
      if (timesAdded != null) 'times_added': timesAdded,
      if (addedAt != null) 'added_at': addedAt,
      if (estimatedGoneAt != null) 'estimated_gone_at': estimatedGoneAt,
      if (status != null) 'status': status,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PantryItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? name,
    Value<String?>? category,
    Value<String?>? quantity,
    Value<int>? timesAdded,
    Value<DateTime>? addedAt,
    Value<DateTime?>? estimatedGoneAt,
    Value<String>? status,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return PantryItemsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      category: category ?? this.category,
      quantity: quantity ?? this.quantity,
      timesAdded: timesAdded ?? this.timesAdded,
      addedAt: addedAt ?? this.addedAt,
      estimatedGoneAt: estimatedGoneAt ?? this.estimatedGoneAt,
      status: status ?? this.status,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (quantity.present) {
      map['quantity'] = Variable<String>(quantity.value);
    }
    if (timesAdded.present) {
      map['times_added'] = Variable<int>(timesAdded.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (estimatedGoneAt.present) {
      map['estimated_gone_at'] = Variable<DateTime>(estimatedGoneAt.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PantryItemsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('name: $name, ')
          ..write('category: $category, ')
          ..write('quantity: $quantity, ')
          ..write('timesAdded: $timesAdded, ')
          ..write('addedAt: $addedAt, ')
          ..write('estimatedGoneAt: $estimatedGoneAt, ')
          ..write('status: $status, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MemoryFactsTable extends MemoryFacts
    with TableInfo<$MemoryFactsTable, MemoryFactRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MemoryFactsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _factMeta = const VerificationMeta('fact');
  @override
  late final GeneratedColumn<String> fact = GeneratedColumn<String>(
    'fact',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    fact,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'memory_facts';
  @override
  VerificationContext validateIntegrity(
    Insertable<MemoryFactRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('fact')) {
      context.handle(
        _factMeta,
        fact.isAcceptableOrUnknown(data['fact']!, _factMeta),
      );
    } else if (isInserting) {
      context.missing(_factMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MemoryFactRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MemoryFactRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      fact: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fact'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $MemoryFactsTable createAlias(String alias) {
    return $MemoryFactsTable(attachedDatabase, alias);
  }
}

class MemoryFactRow extends DataClass implements Insertable<MemoryFactRow> {
  final String id;
  final String userId;
  final String fact;
  final DateTime createdAt;
  final DateTime updatedAt;
  const MemoryFactRow({
    required this.id,
    required this.userId,
    required this.fact,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['user_id'] = Variable<String>(userId);
    map['fact'] = Variable<String>(fact);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  MemoryFactsCompanion toCompanion(bool nullToAbsent) {
    return MemoryFactsCompanion(
      id: Value(id),
      userId: Value(userId),
      fact: Value(fact),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory MemoryFactRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MemoryFactRow(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['user_id']),
      fact: serializer.fromJson<String>(json['fact']),
      createdAt: serializer.fromJson<DateTime>(json['created_at']),
      updatedAt: serializer.fromJson<DateTime>(json['updated_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'user_id': serializer.toJson<String>(userId),
      'fact': serializer.toJson<String>(fact),
      'created_at': serializer.toJson<DateTime>(createdAt),
      'updated_at': serializer.toJson<DateTime>(updatedAt),
    };
  }

  MemoryFactRow copyWith({
    String? id,
    String? userId,
    String? fact,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => MemoryFactRow(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    fact: fact ?? this.fact,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  MemoryFactRow copyWithCompanion(MemoryFactsCompanion data) {
    return MemoryFactRow(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      fact: data.fact.present ? data.fact.value : this.fact,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MemoryFactRow(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('fact: $fact, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, userId, fact, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MemoryFactRow &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.fact == this.fact &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class MemoryFactsCompanion extends UpdateCompanion<MemoryFactRow> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> fact;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const MemoryFactsCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.fact = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MemoryFactsCompanion.insert({
    required String id,
    required String userId,
    required String fact,
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       fact = Value(fact);
  static Insertable<MemoryFactRow> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? fact,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (fact != null) 'fact': fact,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MemoryFactsCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? fact,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return MemoryFactsCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      fact: fact ?? this.fact,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (fact.present) {
      map['fact'] = Variable<String>(fact.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MemoryFactsCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('fact: $fact, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$LocalDb extends GeneratedDatabase {
  _$LocalDb(QueryExecutor e) : super(e);
  $LocalDbManager get managers => $LocalDbManager(this);
  late final $OutboxTable outbox = $OutboxTable(this);
  late final $SyncCursorsTable syncCursors = $SyncCursorsTable(this);
  late final $ProfilesTable profiles = $ProfilesTable(this);
  late final $TilesTable tiles = $TilesTable(this);
  late final $ItemsTable items = $ItemsTable(this);
  late final $RoutinesTable routines = $RoutinesTable(this);
  late final $RoutineLogsTable routineLogs = $RoutineLogsTable(this);
  late final $EventsTable events = $EventsTable(this);
  late final $MetricsTable metrics = $MetricsTable(this);
  late final $MetricEntriesTable metricEntries = $MetricEntriesTable(this);
  late final $PantryItemsTable pantryItems = $PantryItemsTable(this);
  late final $MemoryFactsTable memoryFacts = $MemoryFactsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    outbox,
    syncCursors,
    profiles,
    tiles,
    items,
    routines,
    routineLogs,
    events,
    metrics,
    metricEntries,
    pantryItems,
    memoryFacts,
  ];
  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);
}

typedef $$OutboxTableCreateCompanionBuilder = OutboxCompanion Function({
  Value<int> id,
  required String target,
  required String rowId,
  required String op,
  required String payload,
  Value<int> attempts,
  Value<DateTime> createdAt,
});
typedef $$OutboxTableUpdateCompanionBuilder = OutboxCompanion Function({
  Value<int> id,
  Value<String> target,
  Value<String> rowId,
  Value<String> op,
  Value<String> payload,
  Value<int> attempts,
  Value<DateTime> createdAt,
});

class $$OutboxTableFilterComposer extends Composer<_$LocalDb, $OutboxTable> {
  $$OutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get target => $composableBuilder(
    column: $table.target,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rowId => $composableBuilder(
    column: $table.rowId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get op => $composableBuilder(
    column: $table.op,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OutboxTableOrderingComposer extends Composer<_$LocalDb, $OutboxTable> {
  $$OutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get target => $composableBuilder(
    column: $table.target,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rowId => $composableBuilder(
    column: $table.rowId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get op => $composableBuilder(
    column: $table.op,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OutboxTableAnnotationComposer
    extends Composer<_$LocalDb, $OutboxTable> {
  $$OutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get target =>
      $composableBuilder(column: $table.target, builder: (column) => column);

  GeneratedColumn<String> get rowId =>
      $composableBuilder(column: $table.rowId, builder: (column) => column);

  GeneratedColumn<String> get op =>
      $composableBuilder(column: $table.op, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$OutboxTableTableManager
    extends
        RootTableManager<
          _$LocalDb,
          $OutboxTable,
          OutboxEntry,
          $$OutboxTableFilterComposer,
          $$OutboxTableOrderingComposer,
          $$OutboxTableAnnotationComposer,
          $$OutboxTableCreateCompanionBuilder,
          $$OutboxTableUpdateCompanionBuilder,
          (OutboxEntry, BaseReferences<_$LocalDb, $OutboxTable, OutboxEntry>),
          OutboxEntry,
          PrefetchHooks Function()
        > {
  $$OutboxTableTableManager(_$LocalDb db, $OutboxTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> target = const Value.absent(),
                Value<String> rowId = const Value.absent(),
                Value<String> op = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => OutboxCompanion(
                id: id,
                target: target,
                rowId: rowId,
                op: op,
                payload: payload,
                attempts: attempts,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String target,
                required String rowId,
                required String op,
                required String payload,
                Value<int> attempts = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => OutboxCompanion.insert(
                id: id,
                target: target,
                rowId: rowId,
                op: op,
                payload: payload,
                attempts: attempts,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OutboxTable, OutboxEntry>(table),
                  BaseReferences<_$LocalDb, $OutboxTable, OutboxEntry>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDb,
      $OutboxTable,
      OutboxEntry,
      $$OutboxTableFilterComposer,
      $$OutboxTableOrderingComposer,
      $$OutboxTableAnnotationComposer,
      $$OutboxTableCreateCompanionBuilder,
      $$OutboxTableUpdateCompanionBuilder,
      (OutboxEntry, BaseReferences<_$LocalDb, $OutboxTable, OutboxEntry>),
      OutboxEntry,
      PrefetchHooks Function()
    >;
typedef $$SyncCursorsTableCreateCompanionBuilder =
    SyncCursorsCompanion Function({
      required String target,
      required String lastChange,
      Value<int> rowid,
    });
typedef $$SyncCursorsTableUpdateCompanionBuilder =
    SyncCursorsCompanion Function({
      Value<String> target,
      Value<String> lastChange,
      Value<int> rowid,
    });

class $$SyncCursorsTableFilterComposer
    extends Composer<_$LocalDb, $SyncCursorsTable> {
  $$SyncCursorsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get target => $composableBuilder(
    column: $table.target,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastChange => $composableBuilder(
    column: $table.lastChange,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncCursorsTableOrderingComposer
    extends Composer<_$LocalDb, $SyncCursorsTable> {
  $$SyncCursorsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get target => $composableBuilder(
    column: $table.target,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastChange => $composableBuilder(
    column: $table.lastChange,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncCursorsTableAnnotationComposer
    extends Composer<_$LocalDb, $SyncCursorsTable> {
  $$SyncCursorsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get target =>
      $composableBuilder(column: $table.target, builder: (column) => column);

  GeneratedColumn<String> get lastChange => $composableBuilder(
    column: $table.lastChange,
    builder: (column) => column,
  );
}

class $$SyncCursorsTableTableManager
    extends
        RootTableManager<
          _$LocalDb,
          $SyncCursorsTable,
          SyncCursor,
          $$SyncCursorsTableFilterComposer,
          $$SyncCursorsTableOrderingComposer,
          $$SyncCursorsTableAnnotationComposer,
          $$SyncCursorsTableCreateCompanionBuilder,
          $$SyncCursorsTableUpdateCompanionBuilder,
          (
            SyncCursor,
            BaseReferences<_$LocalDb, $SyncCursorsTable, SyncCursor>,
          ),
          SyncCursor,
          PrefetchHooks Function()
        > {
  $$SyncCursorsTableTableManager(_$LocalDb db, $SyncCursorsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncCursorsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncCursorsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncCursorsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> target = const Value.absent(),
                Value<String> lastChange = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncCursorsCompanion(
                target: target,
                lastChange: lastChange,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String target,
                required String lastChange,
                Value<int> rowid = const Value.absent(),
              }) => SyncCursorsCompanion.insert(
                target: target,
                lastChange: lastChange,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncCursorsTable, SyncCursor>(table),
                  BaseReferences<_$LocalDb, $SyncCursorsTable, SyncCursor>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncCursorsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDb,
      $SyncCursorsTable,
      SyncCursor,
      $$SyncCursorsTableFilterComposer,
      $$SyncCursorsTableOrderingComposer,
      $$SyncCursorsTableAnnotationComposer,
      $$SyncCursorsTableCreateCompanionBuilder,
      $$SyncCursorsTableUpdateCompanionBuilder,
      (SyncCursor, BaseReferences<_$LocalDb, $SyncCursorsTable, SyncCursor>),
      SyncCursor,
      PrefetchHooks Function()
    >;
typedef $$ProfilesTableCreateCompanionBuilder = ProfilesCompanion Function({
  required String id,
  Value<String?> displayName,
  Value<String> locale,
  Value<String> timezone,
  Value<String> theme,
  Value<String> dayRollover,
  Value<String> dayStart,
  Value<String> eveningStart,
  Value<String> eveningDigestAt,
  Value<String> quietFrom,
  Value<String> quietTo,
  Value<String?> mainBlock,
  Value<bool> reduceMotion,
  Value<String> settings,
  Value<DateTime?> aiConsentAt,
  Value<String?> aiConsentVersion,
  Value<DateTime?> onboardedAt,
  Value<DateTime?> lastSeenAt,
  Value<DateTime?> nextRefreshAt,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$ProfilesTableUpdateCompanionBuilder = ProfilesCompanion Function({
  Value<String> id,
  Value<String?> displayName,
  Value<String> locale,
  Value<String> timezone,
  Value<String> theme,
  Value<String> dayRollover,
  Value<String> dayStart,
  Value<String> eveningStart,
  Value<String> eveningDigestAt,
  Value<String> quietFrom,
  Value<String> quietTo,
  Value<String?> mainBlock,
  Value<bool> reduceMotion,
  Value<String> settings,
  Value<DateTime?> aiConsentAt,
  Value<String?> aiConsentVersion,
  Value<DateTime?> onboardedAt,
  Value<DateTime?> lastSeenAt,
  Value<DateTime?> nextRefreshAt,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$ProfilesTableFilterComposer
    extends Composer<_$LocalDb, $ProfilesTable> {
  $$ProfilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get locale => $composableBuilder(
    column: $table.locale,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timezone => $composableBuilder(
    column: $table.timezone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get theme => $composableBuilder(
    column: $table.theme,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dayRollover => $composableBuilder(
    column: $table.dayRollover,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dayStart => $composableBuilder(
    column: $table.dayStart,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get eveningStart => $composableBuilder(
    column: $table.eveningStart,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get eveningDigestAt => $composableBuilder(
    column: $table.eveningDigestAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get quietFrom => $composableBuilder(
    column: $table.quietFrom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get quietTo => $composableBuilder(
    column: $table.quietTo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mainBlock => $composableBuilder(
    column: $table.mainBlock,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get reduceMotion => $composableBuilder(
    column: $table.reduceMotion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get settings => $composableBuilder(
    column: $table.settings,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get aiConsentAt => $composableBuilder(
    column: $table.aiConsentAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get aiConsentVersion => $composableBuilder(
    column: $table.aiConsentVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get onboardedAt => $composableBuilder(
    column: $table.onboardedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastSeenAt => $composableBuilder(
    column: $table.lastSeenAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get nextRefreshAt => $composableBuilder(
    column: $table.nextRefreshAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProfilesTableOrderingComposer
    extends Composer<_$LocalDb, $ProfilesTable> {
  $$ProfilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get locale => $composableBuilder(
    column: $table.locale,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timezone => $composableBuilder(
    column: $table.timezone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get theme => $composableBuilder(
    column: $table.theme,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dayRollover => $composableBuilder(
    column: $table.dayRollover,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dayStart => $composableBuilder(
    column: $table.dayStart,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get eveningStart => $composableBuilder(
    column: $table.eveningStart,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get eveningDigestAt => $composableBuilder(
    column: $table.eveningDigestAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get quietFrom => $composableBuilder(
    column: $table.quietFrom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get quietTo => $composableBuilder(
    column: $table.quietTo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mainBlock => $composableBuilder(
    column: $table.mainBlock,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get reduceMotion => $composableBuilder(
    column: $table.reduceMotion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get settings => $composableBuilder(
    column: $table.settings,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get aiConsentAt => $composableBuilder(
    column: $table.aiConsentAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get aiConsentVersion => $composableBuilder(
    column: $table.aiConsentVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get onboardedAt => $composableBuilder(
    column: $table.onboardedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastSeenAt => $composableBuilder(
    column: $table.lastSeenAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get nextRefreshAt => $composableBuilder(
    column: $table.nextRefreshAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProfilesTableAnnotationComposer
    extends Composer<_$LocalDb, $ProfilesTable> {
  $$ProfilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get locale =>
      $composableBuilder(column: $table.locale, builder: (column) => column);

  GeneratedColumn<String> get timezone =>
      $composableBuilder(column: $table.timezone, builder: (column) => column);

  GeneratedColumn<String> get theme =>
      $composableBuilder(column: $table.theme, builder: (column) => column);

  GeneratedColumn<String> get dayRollover => $composableBuilder(
    column: $table.dayRollover,
    builder: (column) => column,
  );

  GeneratedColumn<String> get dayStart =>
      $composableBuilder(column: $table.dayStart, builder: (column) => column);

  GeneratedColumn<String> get eveningStart => $composableBuilder(
    column: $table.eveningStart,
    builder: (column) => column,
  );

  GeneratedColumn<String> get eveningDigestAt => $composableBuilder(
    column: $table.eveningDigestAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get quietFrom =>
      $composableBuilder(column: $table.quietFrom, builder: (column) => column);

  GeneratedColumn<String> get quietTo =>
      $composableBuilder(column: $table.quietTo, builder: (column) => column);

  GeneratedColumn<String> get mainBlock =>
      $composableBuilder(column: $table.mainBlock, builder: (column) => column);

  GeneratedColumn<bool> get reduceMotion => $composableBuilder(
    column: $table.reduceMotion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get settings =>
      $composableBuilder(column: $table.settings, builder: (column) => column);

  GeneratedColumn<DateTime> get aiConsentAt => $composableBuilder(
    column: $table.aiConsentAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get aiConsentVersion => $composableBuilder(
    column: $table.aiConsentVersion,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get onboardedAt => $composableBuilder(
    column: $table.onboardedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get lastSeenAt => $composableBuilder(
    column: $table.lastSeenAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get nextRefreshAt => $composableBuilder(
    column: $table.nextRefreshAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ProfilesTableTableManager
    extends
        RootTableManager<
          _$LocalDb,
          $ProfilesTable,
          Profile,
          $$ProfilesTableFilterComposer,
          $$ProfilesTableOrderingComposer,
          $$ProfilesTableAnnotationComposer,
          $$ProfilesTableCreateCompanionBuilder,
          $$ProfilesTableUpdateCompanionBuilder,
          (Profile, BaseReferences<_$LocalDb, $ProfilesTable, Profile>),
          Profile,
          PrefetchHooks Function()
        > {
  $$ProfilesTableTableManager(_$LocalDb db, $ProfilesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProfilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProfilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProfilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> displayName = const Value.absent(),
                Value<String> locale = const Value.absent(),
                Value<String> timezone = const Value.absent(),
                Value<String> theme = const Value.absent(),
                Value<String> dayRollover = const Value.absent(),
                Value<String> dayStart = const Value.absent(),
                Value<String> eveningStart = const Value.absent(),
                Value<String> eveningDigestAt = const Value.absent(),
                Value<String> quietFrom = const Value.absent(),
                Value<String> quietTo = const Value.absent(),
                Value<String?> mainBlock = const Value.absent(),
                Value<bool> reduceMotion = const Value.absent(),
                Value<String> settings = const Value.absent(),
                Value<DateTime?> aiConsentAt = const Value.absent(),
                Value<String?> aiConsentVersion = const Value.absent(),
                Value<DateTime?> onboardedAt = const Value.absent(),
                Value<DateTime?> lastSeenAt = const Value.absent(),
                Value<DateTime?> nextRefreshAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProfilesCompanion(
                id: id,
                displayName: displayName,
                locale: locale,
                timezone: timezone,
                theme: theme,
                dayRollover: dayRollover,
                dayStart: dayStart,
                eveningStart: eveningStart,
                eveningDigestAt: eveningDigestAt,
                quietFrom: quietFrom,
                quietTo: quietTo,
                mainBlock: mainBlock,
                reduceMotion: reduceMotion,
                settings: settings,
                aiConsentAt: aiConsentAt,
                aiConsentVersion: aiConsentVersion,
                onboardedAt: onboardedAt,
                lastSeenAt: lastSeenAt,
                nextRefreshAt: nextRefreshAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> displayName = const Value.absent(),
                Value<String> locale = const Value.absent(),
                Value<String> timezone = const Value.absent(),
                Value<String> theme = const Value.absent(),
                Value<String> dayRollover = const Value.absent(),
                Value<String> dayStart = const Value.absent(),
                Value<String> eveningStart = const Value.absent(),
                Value<String> eveningDigestAt = const Value.absent(),
                Value<String> quietFrom = const Value.absent(),
                Value<String> quietTo = const Value.absent(),
                Value<String?> mainBlock = const Value.absent(),
                Value<bool> reduceMotion = const Value.absent(),
                Value<String> settings = const Value.absent(),
                Value<DateTime?> aiConsentAt = const Value.absent(),
                Value<String?> aiConsentVersion = const Value.absent(),
                Value<DateTime?> onboardedAt = const Value.absent(),
                Value<DateTime?> lastSeenAt = const Value.absent(),
                Value<DateTime?> nextRefreshAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProfilesCompanion.insert(
                id: id,
                displayName: displayName,
                locale: locale,
                timezone: timezone,
                theme: theme,
                dayRollover: dayRollover,
                dayStart: dayStart,
                eveningStart: eveningStart,
                eveningDigestAt: eveningDigestAt,
                quietFrom: quietFrom,
                quietTo: quietTo,
                mainBlock: mainBlock,
                reduceMotion: reduceMotion,
                settings: settings,
                aiConsentAt: aiConsentAt,
                aiConsentVersion: aiConsentVersion,
                onboardedAt: onboardedAt,
                lastSeenAt: lastSeenAt,
                nextRefreshAt: nextRefreshAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProfilesTable, Profile>(table),
                  BaseReferences<_$LocalDb, $ProfilesTable, Profile>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProfilesTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDb,
      $ProfilesTable,
      Profile,
      $$ProfilesTableFilterComposer,
      $$ProfilesTableOrderingComposer,
      $$ProfilesTableAnnotationComposer,
      $$ProfilesTableCreateCompanionBuilder,
      $$ProfilesTableUpdateCompanionBuilder,
      (Profile, BaseReferences<_$LocalDb, $ProfilesTable, Profile>),
      Profile,
      PrefetchHooks Function()
    >;
typedef $$TilesTableCreateCompanionBuilder = TilesCompanion Function({
  required String id,
  required String userId,
  required String key,
  required String title,
  Value<String> icon,
  Value<String> tint,
  Value<String> size,
  Value<int> position,
  Value<bool> userPositioned,
  Value<String> pinned,
  Value<String> attention,
  Value<String> state,
  Value<String> blocks,
  Value<String?> statusText,
  Value<DateTime?> statusValidUntil,
  Value<String?> nextUp,
  Value<DateTime?> generatedAt,
  Value<DateTime?> refreshAfter,
  Value<DateTime> lastActivityAt,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$TilesTableUpdateCompanionBuilder = TilesCompanion Function({
  Value<String> id,
  Value<String> userId,
  Value<String> key,
  Value<String> title,
  Value<String> icon,
  Value<String> tint,
  Value<String> size,
  Value<int> position,
  Value<bool> userPositioned,
  Value<String> pinned,
  Value<String> attention,
  Value<String> state,
  Value<String> blocks,
  Value<String?> statusText,
  Value<DateTime?> statusValidUntil,
  Value<String?> nextUp,
  Value<DateTime?> generatedAt,
  Value<DateTime?> refreshAfter,
  Value<DateTime> lastActivityAt,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$TilesTableFilterComposer extends Composer<_$LocalDb, $TilesTable> {
  $$TilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tint => $composableBuilder(
    column: $table.tint,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get userPositioned => $composableBuilder(
    column: $table.userPositioned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pinned => $composableBuilder(
    column: $table.pinned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get attention => $composableBuilder(
    column: $table.attention,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get blocks => $composableBuilder(
    column: $table.blocks,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get statusText => $composableBuilder(
    column: $table.statusText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get statusValidUntil => $composableBuilder(
    column: $table.statusValidUntil,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nextUp => $composableBuilder(
    column: $table.nextUp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get generatedAt => $composableBuilder(
    column: $table.generatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get refreshAfter => $composableBuilder(
    column: $table.refreshAfter,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastActivityAt => $composableBuilder(
    column: $table.lastActivityAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TilesTableOrderingComposer extends Composer<_$LocalDb, $TilesTable> {
  $$TilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tint => $composableBuilder(
    column: $table.tint,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get userPositioned => $composableBuilder(
    column: $table.userPositioned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pinned => $composableBuilder(
    column: $table.pinned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get attention => $composableBuilder(
    column: $table.attention,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get blocks => $composableBuilder(
    column: $table.blocks,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get statusText => $composableBuilder(
    column: $table.statusText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get statusValidUntil => $composableBuilder(
    column: $table.statusValidUntil,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nextUp => $composableBuilder(
    column: $table.nextUp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get generatedAt => $composableBuilder(
    column: $table.generatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get refreshAfter => $composableBuilder(
    column: $table.refreshAfter,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastActivityAt => $composableBuilder(
    column: $table.lastActivityAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TilesTableAnnotationComposer extends Composer<_$LocalDb, $TilesTable> {
  $$TilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<String> get tint =>
      $composableBuilder(column: $table.tint, builder: (column) => column);

  GeneratedColumn<String> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<bool> get userPositioned => $composableBuilder(
    column: $table.userPositioned,
    builder: (column) => column,
  );

  GeneratedColumn<String> get pinned =>
      $composableBuilder(column: $table.pinned, builder: (column) => column);

  GeneratedColumn<String> get attention =>
      $composableBuilder(column: $table.attention, builder: (column) => column);

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<String> get blocks =>
      $composableBuilder(column: $table.blocks, builder: (column) => column);

  GeneratedColumn<String> get statusText => $composableBuilder(
    column: $table.statusText,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get statusValidUntil => $composableBuilder(
    column: $table.statusValidUntil,
    builder: (column) => column,
  );

  GeneratedColumn<String> get nextUp =>
      $composableBuilder(column: $table.nextUp, builder: (column) => column);

  GeneratedColumn<DateTime> get generatedAt => $composableBuilder(
    column: $table.generatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get refreshAfter => $composableBuilder(
    column: $table.refreshAfter,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get lastActivityAt => $composableBuilder(
    column: $table.lastActivityAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$TilesTableTableManager
    extends
        RootTableManager<
          _$LocalDb,
          $TilesTable,
          TileRow,
          $$TilesTableFilterComposer,
          $$TilesTableOrderingComposer,
          $$TilesTableAnnotationComposer,
          $$TilesTableCreateCompanionBuilder,
          $$TilesTableUpdateCompanionBuilder,
          (TileRow, BaseReferences<_$LocalDb, $TilesTable, TileRow>),
          TileRow,
          PrefetchHooks Function()
        > {
  $$TilesTableTableManager(_$LocalDb db, $TilesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> key = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> icon = const Value.absent(),
                Value<String> tint = const Value.absent(),
                Value<String> size = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<bool> userPositioned = const Value.absent(),
                Value<String> pinned = const Value.absent(),
                Value<String> attention = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<String> blocks = const Value.absent(),
                Value<String?> statusText = const Value.absent(),
                Value<DateTime?> statusValidUntil = const Value.absent(),
                Value<String?> nextUp = const Value.absent(),
                Value<DateTime?> generatedAt = const Value.absent(),
                Value<DateTime?> refreshAfter = const Value.absent(),
                Value<DateTime> lastActivityAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TilesCompanion(
                id: id,
                userId: userId,
                key: key,
                title: title,
                icon: icon,
                tint: tint,
                size: size,
                position: position,
                userPositioned: userPositioned,
                pinned: pinned,
                attention: attention,
                state: state,
                blocks: blocks,
                statusText: statusText,
                statusValidUntil: statusValidUntil,
                nextUp: nextUp,
                generatedAt: generatedAt,
                refreshAfter: refreshAfter,
                lastActivityAt: lastActivityAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                required String key,
                required String title,
                Value<String> icon = const Value.absent(),
                Value<String> tint = const Value.absent(),
                Value<String> size = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<bool> userPositioned = const Value.absent(),
                Value<String> pinned = const Value.absent(),
                Value<String> attention = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<String> blocks = const Value.absent(),
                Value<String?> statusText = const Value.absent(),
                Value<DateTime?> statusValidUntil = const Value.absent(),
                Value<String?> nextUp = const Value.absent(),
                Value<DateTime?> generatedAt = const Value.absent(),
                Value<DateTime?> refreshAfter = const Value.absent(),
                Value<DateTime> lastActivityAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TilesCompanion.insert(
                id: id,
                userId: userId,
                key: key,
                title: title,
                icon: icon,
                tint: tint,
                size: size,
                position: position,
                userPositioned: userPositioned,
                pinned: pinned,
                attention: attention,
                state: state,
                blocks: blocks,
                statusText: statusText,
                statusValidUntil: statusValidUntil,
                nextUp: nextUp,
                generatedAt: generatedAt,
                refreshAfter: refreshAfter,
                lastActivityAt: lastActivityAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TilesTable, TileRow>(table),
                  BaseReferences<_$LocalDb, $TilesTable, TileRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TilesTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDb,
      $TilesTable,
      TileRow,
      $$TilesTableFilterComposer,
      $$TilesTableOrderingComposer,
      $$TilesTableAnnotationComposer,
      $$TilesTableCreateCompanionBuilder,
      $$TilesTableUpdateCompanionBuilder,
      (TileRow, BaseReferences<_$LocalDb, $TilesTable, TileRow>),
      TileRow,
      PrefetchHooks Function()
    >;
typedef $$ItemsTableCreateCompanionBuilder = ItemsCompanion Function({
  required String id,
  required String userId,
  Value<String?> tileId,
  required String kind,
  required String title,
  Value<String?> details,
  Value<String?> dueDate,
  Value<String?> dueTime,
  Value<String?> dueWindow,
  Value<int?> estimatedMin,
  Value<int> priority,
  Value<DateTime?> doneAt,
  Value<DateTime?> resurfaceAt,
  Value<int> resurfaceCount,
  Value<DateTime?> deletedAt,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$ItemsTableUpdateCompanionBuilder = ItemsCompanion Function({
  Value<String> id,
  Value<String> userId,
  Value<String?> tileId,
  Value<String> kind,
  Value<String> title,
  Value<String?> details,
  Value<String?> dueDate,
  Value<String?> dueTime,
  Value<String?> dueWindow,
  Value<int?> estimatedMin,
  Value<int> priority,
  Value<DateTime?> doneAt,
  Value<DateTime?> resurfaceAt,
  Value<int> resurfaceCount,
  Value<DateTime?> deletedAt,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$ItemsTableFilterComposer extends Composer<_$LocalDb, $ItemsTable> {
  $$ItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tileId => $composableBuilder(
    column: $table.tileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get details => $composableBuilder(
    column: $table.details,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dueDate => $composableBuilder(
    column: $table.dueDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dueTime => $composableBuilder(
    column: $table.dueTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dueWindow => $composableBuilder(
    column: $table.dueWindow,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get estimatedMin => $composableBuilder(
    column: $table.estimatedMin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get doneAt => $composableBuilder(
    column: $table.doneAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get resurfaceAt => $composableBuilder(
    column: $table.resurfaceAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get resurfaceCount => $composableBuilder(
    column: $table.resurfaceCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ItemsTableOrderingComposer extends Composer<_$LocalDb, $ItemsTable> {
  $$ItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tileId => $composableBuilder(
    column: $table.tileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get details => $composableBuilder(
    column: $table.details,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dueDate => $composableBuilder(
    column: $table.dueDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dueTime => $composableBuilder(
    column: $table.dueTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dueWindow => $composableBuilder(
    column: $table.dueWindow,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get estimatedMin => $composableBuilder(
    column: $table.estimatedMin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get doneAt => $composableBuilder(
    column: $table.doneAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get resurfaceAt => $composableBuilder(
    column: $table.resurfaceAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get resurfaceCount => $composableBuilder(
    column: $table.resurfaceCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ItemsTableAnnotationComposer extends Composer<_$LocalDb, $ItemsTable> {
  $$ItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get tileId =>
      $composableBuilder(column: $table.tileId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get details =>
      $composableBuilder(column: $table.details, builder: (column) => column);

  GeneratedColumn<String> get dueDate =>
      $composableBuilder(column: $table.dueDate, builder: (column) => column);

  GeneratedColumn<String> get dueTime =>
      $composableBuilder(column: $table.dueTime, builder: (column) => column);

  GeneratedColumn<String> get dueWindow =>
      $composableBuilder(column: $table.dueWindow, builder: (column) => column);

  GeneratedColumn<int> get estimatedMin => $composableBuilder(
    column: $table.estimatedMin,
    builder: (column) => column,
  );

  GeneratedColumn<int> get priority =>
      $composableBuilder(column: $table.priority, builder: (column) => column);

  GeneratedColumn<DateTime> get doneAt =>
      $composableBuilder(column: $table.doneAt, builder: (column) => column);

  GeneratedColumn<DateTime> get resurfaceAt => $composableBuilder(
    column: $table.resurfaceAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get resurfaceCount => $composableBuilder(
    column: $table.resurfaceCount,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ItemsTableTableManager
    extends
        RootTableManager<
          _$LocalDb,
          $ItemsTable,
          Item,
          $$ItemsTableFilterComposer,
          $$ItemsTableOrderingComposer,
          $$ItemsTableAnnotationComposer,
          $$ItemsTableCreateCompanionBuilder,
          $$ItemsTableUpdateCompanionBuilder,
          (Item, BaseReferences<_$LocalDb, $ItemsTable, Item>),
          Item,
          PrefetchHooks Function()
        > {
  $$ItemsTableTableManager(_$LocalDb db, $ItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String?> tileId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> details = const Value.absent(),
                Value<String?> dueDate = const Value.absent(),
                Value<String?> dueTime = const Value.absent(),
                Value<String?> dueWindow = const Value.absent(),
                Value<int?> estimatedMin = const Value.absent(),
                Value<int> priority = const Value.absent(),
                Value<DateTime?> doneAt = const Value.absent(),
                Value<DateTime?> resurfaceAt = const Value.absent(),
                Value<int> resurfaceCount = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ItemsCompanion(
                id: id,
                userId: userId,
                tileId: tileId,
                kind: kind,
                title: title,
                details: details,
                dueDate: dueDate,
                dueTime: dueTime,
                dueWindow: dueWindow,
                estimatedMin: estimatedMin,
                priority: priority,
                doneAt: doneAt,
                resurfaceAt: resurfaceAt,
                resurfaceCount: resurfaceCount,
                deletedAt: deletedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                Value<String?> tileId = const Value.absent(),
                required String kind,
                required String title,
                Value<String?> details = const Value.absent(),
                Value<String?> dueDate = const Value.absent(),
                Value<String?> dueTime = const Value.absent(),
                Value<String?> dueWindow = const Value.absent(),
                Value<int?> estimatedMin = const Value.absent(),
                Value<int> priority = const Value.absent(),
                Value<DateTime?> doneAt = const Value.absent(),
                Value<DateTime?> resurfaceAt = const Value.absent(),
                Value<int> resurfaceCount = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ItemsCompanion.insert(
                id: id,
                userId: userId,
                tileId: tileId,
                kind: kind,
                title: title,
                details: details,
                dueDate: dueDate,
                dueTime: dueTime,
                dueWindow: dueWindow,
                estimatedMin: estimatedMin,
                priority: priority,
                doneAt: doneAt,
                resurfaceAt: resurfaceAt,
                resurfaceCount: resurfaceCount,
                deletedAt: deletedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ItemsTable, Item>(table),
                  BaseReferences<_$LocalDb, $ItemsTable, Item>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDb,
      $ItemsTable,
      Item,
      $$ItemsTableFilterComposer,
      $$ItemsTableOrderingComposer,
      $$ItemsTableAnnotationComposer,
      $$ItemsTableCreateCompanionBuilder,
      $$ItemsTableUpdateCompanionBuilder,
      (Item, BaseReferences<_$LocalDb, $ItemsTable, Item>),
      Item,
      PrefetchHooks Function()
    >;
typedef $$RoutinesTableCreateCompanionBuilder = RoutinesCompanion Function({
  required String id,
  required String userId,
  Value<String?> tileId,
  required String title,
  required String scheduleKind,
  Value<String?> rrule,
  required String startsOn,
  Value<int?> intervalDays,
  Value<int?> quotaCount,
  Value<String> quotaPeriod,
  Value<String?> timeOfDay,
  Value<bool> isBareMinimum,
  Value<bool> active,
  Value<String?> nextDueOn,
  Value<DateTime?> deletedAt,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$RoutinesTableUpdateCompanionBuilder = RoutinesCompanion Function({
  Value<String> id,
  Value<String> userId,
  Value<String?> tileId,
  Value<String> title,
  Value<String> scheduleKind,
  Value<String?> rrule,
  Value<String> startsOn,
  Value<int?> intervalDays,
  Value<int?> quotaCount,
  Value<String> quotaPeriod,
  Value<String?> timeOfDay,
  Value<bool> isBareMinimum,
  Value<bool> active,
  Value<String?> nextDueOn,
  Value<DateTime?> deletedAt,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$RoutinesTableFilterComposer
    extends Composer<_$LocalDb, $RoutinesTable> {
  $$RoutinesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tileId => $composableBuilder(
    column: $table.tileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scheduleKind => $composableBuilder(
    column: $table.scheduleKind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rrule => $composableBuilder(
    column: $table.rrule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startsOn => $composableBuilder(
    column: $table.startsOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get intervalDays => $composableBuilder(
    column: $table.intervalDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get quotaCount => $composableBuilder(
    column: $table.quotaCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get quotaPeriod => $composableBuilder(
    column: $table.quotaPeriod,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timeOfDay => $composableBuilder(
    column: $table.timeOfDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isBareMinimum => $composableBuilder(
    column: $table.isBareMinimum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get active => $composableBuilder(
    column: $table.active,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nextDueOn => $composableBuilder(
    column: $table.nextDueOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RoutinesTableOrderingComposer
    extends Composer<_$LocalDb, $RoutinesTable> {
  $$RoutinesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tileId => $composableBuilder(
    column: $table.tileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scheduleKind => $composableBuilder(
    column: $table.scheduleKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rrule => $composableBuilder(
    column: $table.rrule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startsOn => $composableBuilder(
    column: $table.startsOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get intervalDays => $composableBuilder(
    column: $table.intervalDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get quotaCount => $composableBuilder(
    column: $table.quotaCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get quotaPeriod => $composableBuilder(
    column: $table.quotaPeriod,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timeOfDay => $composableBuilder(
    column: $table.timeOfDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isBareMinimum => $composableBuilder(
    column: $table.isBareMinimum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get active => $composableBuilder(
    column: $table.active,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nextDueOn => $composableBuilder(
    column: $table.nextDueOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RoutinesTableAnnotationComposer
    extends Composer<_$LocalDb, $RoutinesTable> {
  $$RoutinesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get tileId =>
      $composableBuilder(column: $table.tileId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get scheduleKind => $composableBuilder(
    column: $table.scheduleKind,
    builder: (column) => column,
  );

  GeneratedColumn<String> get rrule =>
      $composableBuilder(column: $table.rrule, builder: (column) => column);

  GeneratedColumn<String> get startsOn =>
      $composableBuilder(column: $table.startsOn, builder: (column) => column);

  GeneratedColumn<int> get intervalDays => $composableBuilder(
    column: $table.intervalDays,
    builder: (column) => column,
  );

  GeneratedColumn<int> get quotaCount => $composableBuilder(
    column: $table.quotaCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get quotaPeriod => $composableBuilder(
    column: $table.quotaPeriod,
    builder: (column) => column,
  );

  GeneratedColumn<String> get timeOfDay =>
      $composableBuilder(column: $table.timeOfDay, builder: (column) => column);

  GeneratedColumn<bool> get isBareMinimum => $composableBuilder(
    column: $table.isBareMinimum,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get active =>
      $composableBuilder(column: $table.active, builder: (column) => column);

  GeneratedColumn<String> get nextDueOn =>
      $composableBuilder(column: $table.nextDueOn, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$RoutinesTableTableManager
    extends
        RootTableManager<
          _$LocalDb,
          $RoutinesTable,
          Routine,
          $$RoutinesTableFilterComposer,
          $$RoutinesTableOrderingComposer,
          $$RoutinesTableAnnotationComposer,
          $$RoutinesTableCreateCompanionBuilder,
          $$RoutinesTableUpdateCompanionBuilder,
          (Routine, BaseReferences<_$LocalDb, $RoutinesTable, Routine>),
          Routine,
          PrefetchHooks Function()
        > {
  $$RoutinesTableTableManager(_$LocalDb db, $RoutinesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RoutinesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RoutinesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RoutinesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String?> tileId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> scheduleKind = const Value.absent(),
                Value<String?> rrule = const Value.absent(),
                Value<String> startsOn = const Value.absent(),
                Value<int?> intervalDays = const Value.absent(),
                Value<int?> quotaCount = const Value.absent(),
                Value<String> quotaPeriod = const Value.absent(),
                Value<String?> timeOfDay = const Value.absent(),
                Value<bool> isBareMinimum = const Value.absent(),
                Value<bool> active = const Value.absent(),
                Value<String?> nextDueOn = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RoutinesCompanion(
                id: id,
                userId: userId,
                tileId: tileId,
                title: title,
                scheduleKind: scheduleKind,
                rrule: rrule,
                startsOn: startsOn,
                intervalDays: intervalDays,
                quotaCount: quotaCount,
                quotaPeriod: quotaPeriod,
                timeOfDay: timeOfDay,
                isBareMinimum: isBareMinimum,
                active: active,
                nextDueOn: nextDueOn,
                deletedAt: deletedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                Value<String?> tileId = const Value.absent(),
                required String title,
                required String scheduleKind,
                Value<String?> rrule = const Value.absent(),
                required String startsOn,
                Value<int?> intervalDays = const Value.absent(),
                Value<int?> quotaCount = const Value.absent(),
                Value<String> quotaPeriod = const Value.absent(),
                Value<String?> timeOfDay = const Value.absent(),
                Value<bool> isBareMinimum = const Value.absent(),
                Value<bool> active = const Value.absent(),
                Value<String?> nextDueOn = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RoutinesCompanion.insert(
                id: id,
                userId: userId,
                tileId: tileId,
                title: title,
                scheduleKind: scheduleKind,
                rrule: rrule,
                startsOn: startsOn,
                intervalDays: intervalDays,
                quotaCount: quotaCount,
                quotaPeriod: quotaPeriod,
                timeOfDay: timeOfDay,
                isBareMinimum: isBareMinimum,
                active: active,
                nextDueOn: nextDueOn,
                deletedAt: deletedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RoutinesTable, Routine>(table),
                  BaseReferences<_$LocalDb, $RoutinesTable, Routine>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RoutinesTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDb,
      $RoutinesTable,
      Routine,
      $$RoutinesTableFilterComposer,
      $$RoutinesTableOrderingComposer,
      $$RoutinesTableAnnotationComposer,
      $$RoutinesTableCreateCompanionBuilder,
      $$RoutinesTableUpdateCompanionBuilder,
      (Routine, BaseReferences<_$LocalDb, $RoutinesTable, Routine>),
      Routine,
      PrefetchHooks Function()
    >;
typedef $$RoutineLogsTableCreateCompanionBuilder =
    RoutineLogsCompanion Function({
      required String id,
      required String userId,
      required String routineId,
      required String doneOn,
      Value<DateTime> doneAt,
      Value<int> rowid,
    });
typedef $$RoutineLogsTableUpdateCompanionBuilder =
    RoutineLogsCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String> routineId,
      Value<String> doneOn,
      Value<DateTime> doneAt,
      Value<int> rowid,
    });

class $$RoutineLogsTableFilterComposer
    extends Composer<_$LocalDb, $RoutineLogsTable> {
  $$RoutineLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get routineId => $composableBuilder(
    column: $table.routineId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get doneOn => $composableBuilder(
    column: $table.doneOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get doneAt => $composableBuilder(
    column: $table.doneAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RoutineLogsTableOrderingComposer
    extends Composer<_$LocalDb, $RoutineLogsTable> {
  $$RoutineLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get routineId => $composableBuilder(
    column: $table.routineId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get doneOn => $composableBuilder(
    column: $table.doneOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get doneAt => $composableBuilder(
    column: $table.doneAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RoutineLogsTableAnnotationComposer
    extends Composer<_$LocalDb, $RoutineLogsTable> {
  $$RoutineLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get routineId =>
      $composableBuilder(column: $table.routineId, builder: (column) => column);

  GeneratedColumn<String> get doneOn =>
      $composableBuilder(column: $table.doneOn, builder: (column) => column);

  GeneratedColumn<DateTime> get doneAt =>
      $composableBuilder(column: $table.doneAt, builder: (column) => column);
}

class $$RoutineLogsTableTableManager
    extends
        RootTableManager<
          _$LocalDb,
          $RoutineLogsTable,
          RoutineLog,
          $$RoutineLogsTableFilterComposer,
          $$RoutineLogsTableOrderingComposer,
          $$RoutineLogsTableAnnotationComposer,
          $$RoutineLogsTableCreateCompanionBuilder,
          $$RoutineLogsTableUpdateCompanionBuilder,
          (
            RoutineLog,
            BaseReferences<_$LocalDb, $RoutineLogsTable, RoutineLog>,
          ),
          RoutineLog,
          PrefetchHooks Function()
        > {
  $$RoutineLogsTableTableManager(_$LocalDb db, $RoutineLogsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RoutineLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RoutineLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RoutineLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> routineId = const Value.absent(),
                Value<String> doneOn = const Value.absent(),
                Value<DateTime> doneAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RoutineLogsCompanion(
                id: id,
                userId: userId,
                routineId: routineId,
                doneOn: doneOn,
                doneAt: doneAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                required String routineId,
                required String doneOn,
                Value<DateTime> doneAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RoutineLogsCompanion.insert(
                id: id,
                userId: userId,
                routineId: routineId,
                doneOn: doneOn,
                doneAt: doneAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RoutineLogsTable, RoutineLog>(table),
                  BaseReferences<_$LocalDb, $RoutineLogsTable, RoutineLog>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RoutineLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDb,
      $RoutineLogsTable,
      RoutineLog,
      $$RoutineLogsTableFilterComposer,
      $$RoutineLogsTableOrderingComposer,
      $$RoutineLogsTableAnnotationComposer,
      $$RoutineLogsTableCreateCompanionBuilder,
      $$RoutineLogsTableUpdateCompanionBuilder,
      (RoutineLog, BaseReferences<_$LocalDb, $RoutineLogsTable, RoutineLog>),
      RoutineLog,
      PrefetchHooks Function()
    >;
typedef $$EventsTableCreateCompanionBuilder = EventsCompanion Function({
  required String id,
  required String userId,
  Value<String?> tileId,
  required String title,
  required String date,
  Value<String?> time,
  Value<bool> yearly,
  Value<String> remindDaysBefore,
  Value<DateTime?> deletedAt,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$EventsTableUpdateCompanionBuilder = EventsCompanion Function({
  Value<String> id,
  Value<String> userId,
  Value<String?> tileId,
  Value<String> title,
  Value<String> date,
  Value<String?> time,
  Value<bool> yearly,
  Value<String> remindDaysBefore,
  Value<DateTime?> deletedAt,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$EventsTableFilterComposer extends Composer<_$LocalDb, $EventsTable> {
  $$EventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tileId => $composableBuilder(
    column: $table.tileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get time => $composableBuilder(
    column: $table.time,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get yearly => $composableBuilder(
    column: $table.yearly,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remindDaysBefore => $composableBuilder(
    column: $table.remindDaysBefore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EventsTableOrderingComposer extends Composer<_$LocalDb, $EventsTable> {
  $$EventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tileId => $composableBuilder(
    column: $table.tileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get time => $composableBuilder(
    column: $table.time,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get yearly => $composableBuilder(
    column: $table.yearly,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remindDaysBefore => $composableBuilder(
    column: $table.remindDaysBefore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EventsTableAnnotationComposer
    extends Composer<_$LocalDb, $EventsTable> {
  $$EventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get tileId =>
      $composableBuilder(column: $table.tileId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get time =>
      $composableBuilder(column: $table.time, builder: (column) => column);

  GeneratedColumn<bool> get yearly =>
      $composableBuilder(column: $table.yearly, builder: (column) => column);

  GeneratedColumn<String> get remindDaysBefore => $composableBuilder(
    column: $table.remindDaysBefore,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$EventsTableTableManager
    extends
        RootTableManager<
          _$LocalDb,
          $EventsTable,
          Event,
          $$EventsTableFilterComposer,
          $$EventsTableOrderingComposer,
          $$EventsTableAnnotationComposer,
          $$EventsTableCreateCompanionBuilder,
          $$EventsTableUpdateCompanionBuilder,
          (Event, BaseReferences<_$LocalDb, $EventsTable, Event>),
          Event,
          PrefetchHooks Function()
        > {
  $$EventsTableTableManager(_$LocalDb db, $EventsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String?> tileId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> date = const Value.absent(),
                Value<String?> time = const Value.absent(),
                Value<bool> yearly = const Value.absent(),
                Value<String> remindDaysBefore = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EventsCompanion(
                id: id,
                userId: userId,
                tileId: tileId,
                title: title,
                date: date,
                time: time,
                yearly: yearly,
                remindDaysBefore: remindDaysBefore,
                deletedAt: deletedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                Value<String?> tileId = const Value.absent(),
                required String title,
                required String date,
                Value<String?> time = const Value.absent(),
                Value<bool> yearly = const Value.absent(),
                Value<String> remindDaysBefore = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EventsCompanion.insert(
                id: id,
                userId: userId,
                tileId: tileId,
                title: title,
                date: date,
                time: time,
                yearly: yearly,
                remindDaysBefore: remindDaysBefore,
                deletedAt: deletedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EventsTable, Event>(table),
                  BaseReferences<_$LocalDb, $EventsTable, Event>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EventsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDb,
      $EventsTable,
      Event,
      $$EventsTableFilterComposer,
      $$EventsTableOrderingComposer,
      $$EventsTableAnnotationComposer,
      $$EventsTableCreateCompanionBuilder,
      $$EventsTableUpdateCompanionBuilder,
      (Event, BaseReferences<_$LocalDb, $EventsTable, Event>),
      Event,
      PrefetchHooks Function()
    >;
typedef $$MetricsTableCreateCompanionBuilder = MetricsCompanion Function({
  required String id,
  required String userId,
  required String key,
  required String label,
  Value<String?> unit,
  Value<bool> showForecast,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$MetricsTableUpdateCompanionBuilder = MetricsCompanion Function({
  Value<String> id,
  Value<String> userId,
  Value<String> key,
  Value<String> label,
  Value<String?> unit,
  Value<bool> showForecast,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$MetricsTableFilterComposer extends Composer<_$LocalDb, $MetricsTable> {
  $$MetricsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get showForecast => $composableBuilder(
    column: $table.showForecast,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MetricsTableOrderingComposer
    extends Composer<_$LocalDb, $MetricsTable> {
  $$MetricsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get showForecast => $composableBuilder(
    column: $table.showForecast,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MetricsTableAnnotationComposer
    extends Composer<_$LocalDb, $MetricsTable> {
  $$MetricsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => column);

  GeneratedColumn<bool> get showForecast => $composableBuilder(
    column: $table.showForecast,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$MetricsTableTableManager
    extends
        RootTableManager<
          _$LocalDb,
          $MetricsTable,
          Metric,
          $$MetricsTableFilterComposer,
          $$MetricsTableOrderingComposer,
          $$MetricsTableAnnotationComposer,
          $$MetricsTableCreateCompanionBuilder,
          $$MetricsTableUpdateCompanionBuilder,
          (Metric, BaseReferences<_$LocalDb, $MetricsTable, Metric>),
          Metric,
          PrefetchHooks Function()
        > {
  $$MetricsTableTableManager(_$LocalDb db, $MetricsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MetricsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MetricsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MetricsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> key = const Value.absent(),
                Value<String> label = const Value.absent(),
                Value<String?> unit = const Value.absent(),
                Value<bool> showForecast = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MetricsCompanion(
                id: id,
                userId: userId,
                key: key,
                label: label,
                unit: unit,
                showForecast: showForecast,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                required String key,
                required String label,
                Value<String?> unit = const Value.absent(),
                Value<bool> showForecast = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MetricsCompanion.insert(
                id: id,
                userId: userId,
                key: key,
                label: label,
                unit: unit,
                showForecast: showForecast,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MetricsTable, Metric>(table),
                  BaseReferences<_$LocalDb, $MetricsTable, Metric>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MetricsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDb,
      $MetricsTable,
      Metric,
      $$MetricsTableFilterComposer,
      $$MetricsTableOrderingComposer,
      $$MetricsTableAnnotationComposer,
      $$MetricsTableCreateCompanionBuilder,
      $$MetricsTableUpdateCompanionBuilder,
      (Metric, BaseReferences<_$LocalDb, $MetricsTable, Metric>),
      Metric,
      PrefetchHooks Function()
    >;
typedef $$MetricEntriesTableCreateCompanionBuilder =
    MetricEntriesCompanion Function({
      required String id,
      required String userId,
      required String metricId,
      required double value,
      Value<String?> meta,
      Value<DateTime> recordedAt,
      Value<DateTime?> deletedAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });
typedef $$MetricEntriesTableUpdateCompanionBuilder =
    MetricEntriesCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String> metricId,
      Value<double> value,
      Value<String?> meta,
      Value<DateTime> recordedAt,
      Value<DateTime?> deletedAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$MetricEntriesTableFilterComposer
    extends Composer<_$LocalDb, $MetricEntriesTable> {
  $$MetricEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get metricId => $composableBuilder(
    column: $table.metricId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get meta => $composableBuilder(
    column: $table.meta,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get recordedAt => $composableBuilder(
    column: $table.recordedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MetricEntriesTableOrderingComposer
    extends Composer<_$LocalDb, $MetricEntriesTable> {
  $$MetricEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get metricId => $composableBuilder(
    column: $table.metricId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get meta => $composableBuilder(
    column: $table.meta,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get recordedAt => $composableBuilder(
    column: $table.recordedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MetricEntriesTableAnnotationComposer
    extends Composer<_$LocalDb, $MetricEntriesTable> {
  $$MetricEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get metricId =>
      $composableBuilder(column: $table.metricId, builder: (column) => column);

  GeneratedColumn<double> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<String> get meta =>
      $composableBuilder(column: $table.meta, builder: (column) => column);

  GeneratedColumn<DateTime> get recordedAt => $composableBuilder(
    column: $table.recordedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$MetricEntriesTableTableManager
    extends
        RootTableManager<
          _$LocalDb,
          $MetricEntriesTable,
          MetricEntry,
          $$MetricEntriesTableFilterComposer,
          $$MetricEntriesTableOrderingComposer,
          $$MetricEntriesTableAnnotationComposer,
          $$MetricEntriesTableCreateCompanionBuilder,
          $$MetricEntriesTableUpdateCompanionBuilder,
          (
            MetricEntry,
            BaseReferences<_$LocalDb, $MetricEntriesTable, MetricEntry>,
          ),
          MetricEntry,
          PrefetchHooks Function()
        > {
  $$MetricEntriesTableTableManager(_$LocalDb db, $MetricEntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MetricEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MetricEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MetricEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> metricId = const Value.absent(),
                Value<double> value = const Value.absent(),
                Value<String?> meta = const Value.absent(),
                Value<DateTime> recordedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MetricEntriesCompanion(
                id: id,
                userId: userId,
                metricId: metricId,
                value: value,
                meta: meta,
                recordedAt: recordedAt,
                deletedAt: deletedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                required String metricId,
                required double value,
                Value<String?> meta = const Value.absent(),
                Value<DateTime> recordedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MetricEntriesCompanion.insert(
                id: id,
                userId: userId,
                metricId: metricId,
                value: value,
                meta: meta,
                recordedAt: recordedAt,
                deletedAt: deletedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MetricEntriesTable, MetricEntry>(table),
                  BaseReferences<_$LocalDb, $MetricEntriesTable, MetricEntry>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MetricEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDb,
      $MetricEntriesTable,
      MetricEntry,
      $$MetricEntriesTableFilterComposer,
      $$MetricEntriesTableOrderingComposer,
      $$MetricEntriesTableAnnotationComposer,
      $$MetricEntriesTableCreateCompanionBuilder,
      $$MetricEntriesTableUpdateCompanionBuilder,
      (
        MetricEntry,
        BaseReferences<_$LocalDb, $MetricEntriesTable, MetricEntry>,
      ),
      MetricEntry,
      PrefetchHooks Function()
    >;
typedef $$PantryItemsTableCreateCompanionBuilder =
    PantryItemsCompanion Function({
      required String id,
      required String userId,
      required String name,
      Value<String?> category,
      Value<String?> quantity,
      Value<int> timesAdded,
      Value<DateTime> addedAt,
      Value<DateTime?> estimatedGoneAt,
      Value<String> status,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });
typedef $$PantryItemsTableUpdateCompanionBuilder =
    PantryItemsCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String> name,
      Value<String?> category,
      Value<String?> quantity,
      Value<int> timesAdded,
      Value<DateTime> addedAt,
      Value<DateTime?> estimatedGoneAt,
      Value<String> status,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$PantryItemsTableFilterComposer
    extends Composer<_$LocalDb, $PantryItemsTable> {
  $$PantryItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timesAdded => $composableBuilder(
    column: $table.timesAdded,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get estimatedGoneAt => $composableBuilder(
    column: $table.estimatedGoneAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PantryItemsTableOrderingComposer
    extends Composer<_$LocalDb, $PantryItemsTable> {
  $$PantryItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timesAdded => $composableBuilder(
    column: $table.timesAdded,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get estimatedGoneAt => $composableBuilder(
    column: $table.estimatedGoneAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PantryItemsTableAnnotationComposer
    extends Composer<_$LocalDb, $PantryItemsTable> {
  $$PantryItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get quantity =>
      $composableBuilder(column: $table.quantity, builder: (column) => column);

  GeneratedColumn<int> get timesAdded => $composableBuilder(
    column: $table.timesAdded,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get estimatedGoneAt => $composableBuilder(
    column: $table.estimatedGoneAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PantryItemsTableTableManager
    extends
        RootTableManager<
          _$LocalDb,
          $PantryItemsTable,
          PantryItem,
          $$PantryItemsTableFilterComposer,
          $$PantryItemsTableOrderingComposer,
          $$PantryItemsTableAnnotationComposer,
          $$PantryItemsTableCreateCompanionBuilder,
          $$PantryItemsTableUpdateCompanionBuilder,
          (
            PantryItem,
            BaseReferences<_$LocalDb, $PantryItemsTable, PantryItem>,
          ),
          PantryItem,
          PrefetchHooks Function()
        > {
  $$PantryItemsTableTableManager(_$LocalDb db, $PantryItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PantryItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PantryItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PantryItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> category = const Value.absent(),
                Value<String?> quantity = const Value.absent(),
                Value<int> timesAdded = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<DateTime?> estimatedGoneAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PantryItemsCompanion(
                id: id,
                userId: userId,
                name: name,
                category: category,
                quantity: quantity,
                timesAdded: timesAdded,
                addedAt: addedAt,
                estimatedGoneAt: estimatedGoneAt,
                status: status,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                required String name,
                Value<String?> category = const Value.absent(),
                Value<String?> quantity = const Value.absent(),
                Value<int> timesAdded = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<DateTime?> estimatedGoneAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PantryItemsCompanion.insert(
                id: id,
                userId: userId,
                name: name,
                category: category,
                quantity: quantity,
                timesAdded: timesAdded,
                addedAt: addedAt,
                estimatedGoneAt: estimatedGoneAt,
                status: status,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PantryItemsTable, PantryItem>(table),
                  BaseReferences<_$LocalDb, $PantryItemsTable, PantryItem>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PantryItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDb,
      $PantryItemsTable,
      PantryItem,
      $$PantryItemsTableFilterComposer,
      $$PantryItemsTableOrderingComposer,
      $$PantryItemsTableAnnotationComposer,
      $$PantryItemsTableCreateCompanionBuilder,
      $$PantryItemsTableUpdateCompanionBuilder,
      (PantryItem, BaseReferences<_$LocalDb, $PantryItemsTable, PantryItem>),
      PantryItem,
      PrefetchHooks Function()
    >;
typedef $$MemoryFactsTableCreateCompanionBuilder =
    MemoryFactsCompanion Function({
      required String id,
      required String userId,
      required String fact,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });
typedef $$MemoryFactsTableUpdateCompanionBuilder =
    MemoryFactsCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String> fact,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$MemoryFactsTableFilterComposer
    extends Composer<_$LocalDb, $MemoryFactsTable> {
  $$MemoryFactsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fact => $composableBuilder(
    column: $table.fact,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MemoryFactsTableOrderingComposer
    extends Composer<_$LocalDb, $MemoryFactsTable> {
  $$MemoryFactsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fact => $composableBuilder(
    column: $table.fact,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MemoryFactsTableAnnotationComposer
    extends Composer<_$LocalDb, $MemoryFactsTable> {
  $$MemoryFactsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get fact =>
      $composableBuilder(column: $table.fact, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$MemoryFactsTableTableManager
    extends
        RootTableManager<
          _$LocalDb,
          $MemoryFactsTable,
          MemoryFactRow,
          $$MemoryFactsTableFilterComposer,
          $$MemoryFactsTableOrderingComposer,
          $$MemoryFactsTableAnnotationComposer,
          $$MemoryFactsTableCreateCompanionBuilder,
          $$MemoryFactsTableUpdateCompanionBuilder,
          (
            MemoryFactRow,
            BaseReferences<_$LocalDb, $MemoryFactsTable, MemoryFactRow>,
          ),
          MemoryFactRow,
          PrefetchHooks Function()
        > {
  $$MemoryFactsTableTableManager(_$LocalDb db, $MemoryFactsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MemoryFactsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MemoryFactsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MemoryFactsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> fact = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MemoryFactsCompanion(
                id: id,
                userId: userId,
                fact: fact,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                required String fact,
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MemoryFactsCompanion.insert(
                id: id,
                userId: userId,
                fact: fact,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MemoryFactsTable, MemoryFactRow>(table),
                  BaseReferences<_$LocalDb, $MemoryFactsTable, MemoryFactRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MemoryFactsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDb,
      $MemoryFactsTable,
      MemoryFactRow,
      $$MemoryFactsTableFilterComposer,
      $$MemoryFactsTableOrderingComposer,
      $$MemoryFactsTableAnnotationComposer,
      $$MemoryFactsTableCreateCompanionBuilder,
      $$MemoryFactsTableUpdateCompanionBuilder,
      (
        MemoryFactRow,
        BaseReferences<_$LocalDb, $MemoryFactsTable, MemoryFactRow>,
      ),
      MemoryFactRow,
      PrefetchHooks Function()
    >;

class $LocalDbManager {
  final _$LocalDb _db;
  $LocalDbManager(this._db);
  $$OutboxTableTableManager get outbox =>
      $$OutboxTableTableManager(_db, _db.outbox);
  $$SyncCursorsTableTableManager get syncCursors =>
      $$SyncCursorsTableTableManager(_db, _db.syncCursors);
  $$ProfilesTableTableManager get profiles =>
      $$ProfilesTableTableManager(_db, _db.profiles);
  $$TilesTableTableManager get tiles =>
      $$TilesTableTableManager(_db, _db.tiles);
  $$ItemsTableTableManager get items =>
      $$ItemsTableTableManager(_db, _db.items);
  $$RoutinesTableTableManager get routines =>
      $$RoutinesTableTableManager(_db, _db.routines);
  $$RoutineLogsTableTableManager get routineLogs =>
      $$RoutineLogsTableTableManager(_db, _db.routineLogs);
  $$EventsTableTableManager get events =>
      $$EventsTableTableManager(_db, _db.events);
  $$MetricsTableTableManager get metrics =>
      $$MetricsTableTableManager(_db, _db.metrics);
  $$MetricEntriesTableTableManager get metricEntries =>
      $$MetricEntriesTableTableManager(_db, _db.metricEntries);
  $$PantryItemsTableTableManager get pantryItems =>
      $$PantryItemsTableTableManager(_db, _db.pantryItems);
  $$MemoryFactsTableTableManager get memoryFacts =>
      $$MemoryFactsTableTableManager(_db, _db.memoryFacts);
}
