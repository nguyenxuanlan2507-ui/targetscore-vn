// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $ShootersTable extends Shooters
    with TableInfo<$ShootersTable, ShooterRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShootersTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 50,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _fullNameMeta = const VerificationMeta(
    'fullName',
  );
  @override
  late final GeneratedColumn<String> fullName = GeneratedColumn<String>(
    'full_name',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 200,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rankMeta = const VerificationMeta('rank');
  @override
  late final GeneratedColumn<String> rank = GeneratedColumn<String>(
    'rank',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
    code,
    fullName,
    rank,
    unit,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'shooters';
  @override
  VerificationContext validateIntegrity(
    Insertable<ShooterRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('full_name')) {
      context.handle(
        _fullNameMeta,
        fullName.isAcceptableOrUnknown(data['full_name']!, _fullNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fullNameMeta);
    }
    if (data.containsKey('rank')) {
      context.handle(
        _rankMeta,
        rank.isAcceptableOrUnknown(data['rank']!, _rankMeta),
      );
    }
    if (data.containsKey('unit')) {
      context.handle(
        _unitMeta,
        unit.isAcceptableOrUnknown(data['unit']!, _unitMeta),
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
  ShooterRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ShooterRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      fullName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}full_name'],
      )!,
      rank: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rank'],
      ),
      unit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $ShootersTable createAlias(String alias) {
    return $ShootersTable(attachedDatabase, alias);
  }
}

class ShooterRow extends DataClass implements Insertable<ShooterRow> {
  final int id;
  final String code;
  final String fullName;
  final String? rank;
  final String? unit;
  final DateTime createdAt;
  const ShooterRow({
    required this.id,
    required this.code,
    required this.fullName,
    this.rank,
    this.unit,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['code'] = Variable<String>(code);
    map['full_name'] = Variable<String>(fullName);
    if (!nullToAbsent || rank != null) {
      map['rank'] = Variable<String>(rank);
    }
    if (!nullToAbsent || unit != null) {
      map['unit'] = Variable<String>(unit);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  ShootersCompanion toCompanion(bool nullToAbsent) {
    return ShootersCompanion(
      id: Value(id),
      code: Value(code),
      fullName: Value(fullName),
      rank: rank == null && nullToAbsent ? const Value.absent() : Value(rank),
      unit: unit == null && nullToAbsent ? const Value.absent() : Value(unit),
      createdAt: Value(createdAt),
    );
  }

  factory ShooterRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ShooterRow(
      id: serializer.fromJson<int>(json['id']),
      code: serializer.fromJson<String>(json['code']),
      fullName: serializer.fromJson<String>(json['fullName']),
      rank: serializer.fromJson<String?>(json['rank']),
      unit: serializer.fromJson<String?>(json['unit']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'code': serializer.toJson<String>(code),
      'fullName': serializer.toJson<String>(fullName),
      'rank': serializer.toJson<String?>(rank),
      'unit': serializer.toJson<String?>(unit),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  ShooterRow copyWith({
    int? id,
    String? code,
    String? fullName,
    Value<String?> rank = const Value.absent(),
    Value<String?> unit = const Value.absent(),
    DateTime? createdAt,
  }) => ShooterRow(
    id: id ?? this.id,
    code: code ?? this.code,
    fullName: fullName ?? this.fullName,
    rank: rank.present ? rank.value : this.rank,
    unit: unit.present ? unit.value : this.unit,
    createdAt: createdAt ?? this.createdAt,
  );
  ShooterRow copyWithCompanion(ShootersCompanion data) {
    return ShooterRow(
      id: data.id.present ? data.id.value : this.id,
      code: data.code.present ? data.code.value : this.code,
      fullName: data.fullName.present ? data.fullName.value : this.fullName,
      rank: data.rank.present ? data.rank.value : this.rank,
      unit: data.unit.present ? data.unit.value : this.unit,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ShooterRow(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('fullName: $fullName, ')
          ..write('rank: $rank, ')
          ..write('unit: $unit, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, code, fullName, rank, unit, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ShooterRow &&
          other.id == this.id &&
          other.code == this.code &&
          other.fullName == this.fullName &&
          other.rank == this.rank &&
          other.unit == this.unit &&
          other.createdAt == this.createdAt);
}

class ShootersCompanion extends UpdateCompanion<ShooterRow> {
  final Value<int> id;
  final Value<String> code;
  final Value<String> fullName;
  final Value<String?> rank;
  final Value<String?> unit;
  final Value<DateTime> createdAt;
  const ShootersCompanion({
    this.id = const Value.absent(),
    this.code = const Value.absent(),
    this.fullName = const Value.absent(),
    this.rank = const Value.absent(),
    this.unit = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  ShootersCompanion.insert({
    this.id = const Value.absent(),
    required String code,
    required String fullName,
    this.rank = const Value.absent(),
    this.unit = const Value.absent(),
    this.createdAt = const Value.absent(),
  }) : code = Value(code),
       fullName = Value(fullName);
  static Insertable<ShooterRow> custom({
    Expression<int>? id,
    Expression<String>? code,
    Expression<String>? fullName,
    Expression<String>? rank,
    Expression<String>? unit,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (code != null) 'code': code,
      if (fullName != null) 'full_name': fullName,
      if (rank != null) 'rank': rank,
      if (unit != null) 'unit': unit,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  ShootersCompanion copyWith({
    Value<int>? id,
    Value<String>? code,
    Value<String>? fullName,
    Value<String?>? rank,
    Value<String?>? unit,
    Value<DateTime>? createdAt,
  }) {
    return ShootersCompanion(
      id: id ?? this.id,
      code: code ?? this.code,
      fullName: fullName ?? this.fullName,
      rank: rank ?? this.rank,
      unit: unit ?? this.unit,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (fullName.present) {
      map['full_name'] = Variable<String>(fullName.value);
    }
    if (rank.present) {
      map['rank'] = Variable<String>(rank.value);
    }
    if (unit.present) {
      map['unit'] = Variable<String>(unit.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShootersCompanion(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('fullName: $fullName, ')
          ..write('rank: $rank, ')
          ..write('unit: $unit, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $SessionsTable extends Sessions
    with TableInfo<$SessionsTable, SessionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 200,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _distanceMMeta = const VerificationMeta(
    'distanceM',
  );
  @override
  late final GeneratedColumn<double> distanceM = GeneratedColumn<double>(
    'distance_m',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _templateIdMeta = const VerificationMeta(
    'templateId',
  );
  @override
  late final GeneratedColumn<String> templateId = GeneratedColumn<String>(
    'template_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _templateJsonMeta = const VerificationMeta(
    'templateJson',
  );
  @override
  late final GeneratedColumn<String> templateJson = GeneratedColumn<String>(
    'template_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _caliberNameMeta = const VerificationMeta(
    'caliberName',
  );
  @override
  late final GeneratedColumn<String> caliberName = GeneratedColumn<String>(
    'caliber_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _caliberMmMeta = const VerificationMeta(
    'caliberMm',
  );
  @override
  late final GeneratedColumn<double> caliberMm = GeneratedColumn<double>(
    'caliber_mm',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _shotsPerRoundMeta = const VerificationMeta(
    'shotsPerRound',
  );
  @override
  late final GeneratedColumn<int> shotsPerRound = GeneratedColumn<int>(
    'shots_per_round',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scoringRuleMeta = const VerificationMeta(
    'scoringRule',
  );
  @override
  late final GeneratedColumn<String> scoringRule = GeneratedColumn<String>(
    'scoring_rule',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _weatherNoteMeta = const VerificationMeta(
    'weatherNote',
  );
  @override
  late final GeneratedColumn<String> weatherNote = GeneratedColumn<String>(
    'weather_note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _clickUnitMeta = const VerificationMeta(
    'clickUnit',
  );
  @override
  late final GeneratedColumn<String> clickUnit = GeneratedColumn<String>(
    'click_unit',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _clickValueMeta = const VerificationMeta(
    'clickValue',
  );
  @override
  late final GeneratedColumn<double> clickValue = GeneratedColumn<double>(
    'click_value',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _weaponCodeMeta = const VerificationMeta(
    'weaponCode',
  );
  @override
  late final GeneratedColumn<String> weaponCode = GeneratedColumn<String>(
    'weapon_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _courseCodeMeta = const VerificationMeta(
    'courseCode',
  );
  @override
  late final GeneratedColumn<String> courseCode = GeneratedColumn<String>(
    'course_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _courseSlotsJsonMeta = const VerificationMeta(
    'courseSlotsJson',
  );
  @override
  late final GeneratedColumn<String> courseSlotsJson = GeneratedColumn<String>(
    'course_slots_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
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
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    distanceM,
    templateId,
    templateJson,
    caliberName,
    caliberMm,
    shotsPerRound,
    scoringRule,
    weatherNote,
    clickUnit,
    clickValue,
    weaponCode,
    courseCode,
    courseSlotsJson,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<SessionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('distance_m')) {
      context.handle(
        _distanceMMeta,
        distanceM.isAcceptableOrUnknown(data['distance_m']!, _distanceMMeta),
      );
    } else if (isInserting) {
      context.missing(_distanceMMeta);
    }
    if (data.containsKey('template_id')) {
      context.handle(
        _templateIdMeta,
        templateId.isAcceptableOrUnknown(data['template_id']!, _templateIdMeta),
      );
    } else if (isInserting) {
      context.missing(_templateIdMeta);
    }
    if (data.containsKey('template_json')) {
      context.handle(
        _templateJsonMeta,
        templateJson.isAcceptableOrUnknown(
          data['template_json']!,
          _templateJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_templateJsonMeta);
    }
    if (data.containsKey('caliber_name')) {
      context.handle(
        _caliberNameMeta,
        caliberName.isAcceptableOrUnknown(
          data['caliber_name']!,
          _caliberNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_caliberNameMeta);
    }
    if (data.containsKey('caliber_mm')) {
      context.handle(
        _caliberMmMeta,
        caliberMm.isAcceptableOrUnknown(data['caliber_mm']!, _caliberMmMeta),
      );
    } else if (isInserting) {
      context.missing(_caliberMmMeta);
    }
    if (data.containsKey('shots_per_round')) {
      context.handle(
        _shotsPerRoundMeta,
        shotsPerRound.isAcceptableOrUnknown(
          data['shots_per_round']!,
          _shotsPerRoundMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_shotsPerRoundMeta);
    }
    if (data.containsKey('scoring_rule')) {
      context.handle(
        _scoringRuleMeta,
        scoringRule.isAcceptableOrUnknown(
          data['scoring_rule']!,
          _scoringRuleMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_scoringRuleMeta);
    }
    if (data.containsKey('weather_note')) {
      context.handle(
        _weatherNoteMeta,
        weatherNote.isAcceptableOrUnknown(
          data['weather_note']!,
          _weatherNoteMeta,
        ),
      );
    }
    if (data.containsKey('click_unit')) {
      context.handle(
        _clickUnitMeta,
        clickUnit.isAcceptableOrUnknown(data['click_unit']!, _clickUnitMeta),
      );
    }
    if (data.containsKey('click_value')) {
      context.handle(
        _clickValueMeta,
        clickValue.isAcceptableOrUnknown(data['click_value']!, _clickValueMeta),
      );
    }
    if (data.containsKey('weapon_code')) {
      context.handle(
        _weaponCodeMeta,
        weaponCode.isAcceptableOrUnknown(data['weapon_code']!, _weaponCodeMeta),
      );
    }
    if (data.containsKey('course_code')) {
      context.handle(
        _courseCodeMeta,
        courseCode.isAcceptableOrUnknown(data['course_code']!, _courseCodeMeta),
      );
    }
    if (data.containsKey('course_slots_json')) {
      context.handle(
        _courseSlotsJsonMeta,
        courseSlotsJson.isAcceptableOrUnknown(
          data['course_slots_json']!,
          _courseSlotsJsonMeta,
        ),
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
  SessionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      distanceM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}distance_m'],
      )!,
      templateId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}template_id'],
      )!,
      templateJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}template_json'],
      )!,
      caliberName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}caliber_name'],
      )!,
      caliberMm: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}caliber_mm'],
      )!,
      shotsPerRound: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}shots_per_round'],
      )!,
      scoringRule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scoring_rule'],
      )!,
      weatherNote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}weather_note'],
      ),
      clickUnit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}click_unit'],
      ),
      clickValue: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}click_value'],
      ),
      weaponCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}weapon_code'],
      ),
      courseCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}course_code'],
      ),
      courseSlotsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}course_slots_json'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $SessionsTable createAlias(String alias) {
    return $SessionsTable(attachedDatabase, alias);
  }
}

class SessionRow extends DataClass implements Insertable<SessionRow> {
  final int id;
  final String name;
  final double distanceM;
  final String templateId;
  final String templateJson;
  final String caliberName;
  final double caliberMm;
  final int shotsPerRound;
  final String scoringRule;
  final String? weatherNote;
  final String? clickUnit;
  final double? clickValue;
  final String? weaponCode;
  final String? courseCode;
  final String? courseSlotsJson;
  final DateTime createdAt;
  const SessionRow({
    required this.id,
    required this.name,
    required this.distanceM,
    required this.templateId,
    required this.templateJson,
    required this.caliberName,
    required this.caliberMm,
    required this.shotsPerRound,
    required this.scoringRule,
    this.weatherNote,
    this.clickUnit,
    this.clickValue,
    this.weaponCode,
    this.courseCode,
    this.courseSlotsJson,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['distance_m'] = Variable<double>(distanceM);
    map['template_id'] = Variable<String>(templateId);
    map['template_json'] = Variable<String>(templateJson);
    map['caliber_name'] = Variable<String>(caliberName);
    map['caliber_mm'] = Variable<double>(caliberMm);
    map['shots_per_round'] = Variable<int>(shotsPerRound);
    map['scoring_rule'] = Variable<String>(scoringRule);
    if (!nullToAbsent || weatherNote != null) {
      map['weather_note'] = Variable<String>(weatherNote);
    }
    if (!nullToAbsent || clickUnit != null) {
      map['click_unit'] = Variable<String>(clickUnit);
    }
    if (!nullToAbsent || clickValue != null) {
      map['click_value'] = Variable<double>(clickValue);
    }
    if (!nullToAbsent || weaponCode != null) {
      map['weapon_code'] = Variable<String>(weaponCode);
    }
    if (!nullToAbsent || courseCode != null) {
      map['course_code'] = Variable<String>(courseCode);
    }
    if (!nullToAbsent || courseSlotsJson != null) {
      map['course_slots_json'] = Variable<String>(courseSlotsJson);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  SessionsCompanion toCompanion(bool nullToAbsent) {
    return SessionsCompanion(
      id: Value(id),
      name: Value(name),
      distanceM: Value(distanceM),
      templateId: Value(templateId),
      templateJson: Value(templateJson),
      caliberName: Value(caliberName),
      caliberMm: Value(caliberMm),
      shotsPerRound: Value(shotsPerRound),
      scoringRule: Value(scoringRule),
      weatherNote: weatherNote == null && nullToAbsent
          ? const Value.absent()
          : Value(weatherNote),
      clickUnit: clickUnit == null && nullToAbsent
          ? const Value.absent()
          : Value(clickUnit),
      clickValue: clickValue == null && nullToAbsent
          ? const Value.absent()
          : Value(clickValue),
      weaponCode: weaponCode == null && nullToAbsent
          ? const Value.absent()
          : Value(weaponCode),
      courseCode: courseCode == null && nullToAbsent
          ? const Value.absent()
          : Value(courseCode),
      courseSlotsJson: courseSlotsJson == null && nullToAbsent
          ? const Value.absent()
          : Value(courseSlotsJson),
      createdAt: Value(createdAt),
    );
  }

  factory SessionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionRow(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      distanceM: serializer.fromJson<double>(json['distanceM']),
      templateId: serializer.fromJson<String>(json['templateId']),
      templateJson: serializer.fromJson<String>(json['templateJson']),
      caliberName: serializer.fromJson<String>(json['caliberName']),
      caliberMm: serializer.fromJson<double>(json['caliberMm']),
      shotsPerRound: serializer.fromJson<int>(json['shotsPerRound']),
      scoringRule: serializer.fromJson<String>(json['scoringRule']),
      weatherNote: serializer.fromJson<String?>(json['weatherNote']),
      clickUnit: serializer.fromJson<String?>(json['clickUnit']),
      clickValue: serializer.fromJson<double?>(json['clickValue']),
      weaponCode: serializer.fromJson<String?>(json['weaponCode']),
      courseCode: serializer.fromJson<String?>(json['courseCode']),
      courseSlotsJson: serializer.fromJson<String?>(json['courseSlotsJson']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'distanceM': serializer.toJson<double>(distanceM),
      'templateId': serializer.toJson<String>(templateId),
      'templateJson': serializer.toJson<String>(templateJson),
      'caliberName': serializer.toJson<String>(caliberName),
      'caliberMm': serializer.toJson<double>(caliberMm),
      'shotsPerRound': serializer.toJson<int>(shotsPerRound),
      'scoringRule': serializer.toJson<String>(scoringRule),
      'weatherNote': serializer.toJson<String?>(weatherNote),
      'clickUnit': serializer.toJson<String?>(clickUnit),
      'clickValue': serializer.toJson<double?>(clickValue),
      'weaponCode': serializer.toJson<String?>(weaponCode),
      'courseCode': serializer.toJson<String?>(courseCode),
      'courseSlotsJson': serializer.toJson<String?>(courseSlotsJson),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  SessionRow copyWith({
    int? id,
    String? name,
    double? distanceM,
    String? templateId,
    String? templateJson,
    String? caliberName,
    double? caliberMm,
    int? shotsPerRound,
    String? scoringRule,
    Value<String?> weatherNote = const Value.absent(),
    Value<String?> clickUnit = const Value.absent(),
    Value<double?> clickValue = const Value.absent(),
    Value<String?> weaponCode = const Value.absent(),
    Value<String?> courseCode = const Value.absent(),
    Value<String?> courseSlotsJson = const Value.absent(),
    DateTime? createdAt,
  }) => SessionRow(
    id: id ?? this.id,
    name: name ?? this.name,
    distanceM: distanceM ?? this.distanceM,
    templateId: templateId ?? this.templateId,
    templateJson: templateJson ?? this.templateJson,
    caliberName: caliberName ?? this.caliberName,
    caliberMm: caliberMm ?? this.caliberMm,
    shotsPerRound: shotsPerRound ?? this.shotsPerRound,
    scoringRule: scoringRule ?? this.scoringRule,
    weatherNote: weatherNote.present ? weatherNote.value : this.weatherNote,
    clickUnit: clickUnit.present ? clickUnit.value : this.clickUnit,
    clickValue: clickValue.present ? clickValue.value : this.clickValue,
    weaponCode: weaponCode.present ? weaponCode.value : this.weaponCode,
    courseCode: courseCode.present ? courseCode.value : this.courseCode,
    courseSlotsJson: courseSlotsJson.present
        ? courseSlotsJson.value
        : this.courseSlotsJson,
    createdAt: createdAt ?? this.createdAt,
  );
  SessionRow copyWithCompanion(SessionsCompanion data) {
    return SessionRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      distanceM: data.distanceM.present ? data.distanceM.value : this.distanceM,
      templateId: data.templateId.present
          ? data.templateId.value
          : this.templateId,
      templateJson: data.templateJson.present
          ? data.templateJson.value
          : this.templateJson,
      caliberName: data.caliberName.present
          ? data.caliberName.value
          : this.caliberName,
      caliberMm: data.caliberMm.present ? data.caliberMm.value : this.caliberMm,
      shotsPerRound: data.shotsPerRound.present
          ? data.shotsPerRound.value
          : this.shotsPerRound,
      scoringRule: data.scoringRule.present
          ? data.scoringRule.value
          : this.scoringRule,
      weatherNote: data.weatherNote.present
          ? data.weatherNote.value
          : this.weatherNote,
      clickUnit: data.clickUnit.present ? data.clickUnit.value : this.clickUnit,
      clickValue: data.clickValue.present
          ? data.clickValue.value
          : this.clickValue,
      weaponCode: data.weaponCode.present
          ? data.weaponCode.value
          : this.weaponCode,
      courseCode: data.courseCode.present
          ? data.courseCode.value
          : this.courseCode,
      courseSlotsJson: data.courseSlotsJson.present
          ? data.courseSlotsJson.value
          : this.courseSlotsJson,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('distanceM: $distanceM, ')
          ..write('templateId: $templateId, ')
          ..write('templateJson: $templateJson, ')
          ..write('caliberName: $caliberName, ')
          ..write('caliberMm: $caliberMm, ')
          ..write('shotsPerRound: $shotsPerRound, ')
          ..write('scoringRule: $scoringRule, ')
          ..write('weatherNote: $weatherNote, ')
          ..write('clickUnit: $clickUnit, ')
          ..write('clickValue: $clickValue, ')
          ..write('weaponCode: $weaponCode, ')
          ..write('courseCode: $courseCode, ')
          ..write('courseSlotsJson: $courseSlotsJson, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    distanceM,
    templateId,
    templateJson,
    caliberName,
    caliberMm,
    shotsPerRound,
    scoringRule,
    weatherNote,
    clickUnit,
    clickValue,
    weaponCode,
    courseCode,
    courseSlotsJson,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.distanceM == this.distanceM &&
          other.templateId == this.templateId &&
          other.templateJson == this.templateJson &&
          other.caliberName == this.caliberName &&
          other.caliberMm == this.caliberMm &&
          other.shotsPerRound == this.shotsPerRound &&
          other.scoringRule == this.scoringRule &&
          other.weatherNote == this.weatherNote &&
          other.clickUnit == this.clickUnit &&
          other.clickValue == this.clickValue &&
          other.weaponCode == this.weaponCode &&
          other.courseCode == this.courseCode &&
          other.courseSlotsJson == this.courseSlotsJson &&
          other.createdAt == this.createdAt);
}

class SessionsCompanion extends UpdateCompanion<SessionRow> {
  final Value<int> id;
  final Value<String> name;
  final Value<double> distanceM;
  final Value<String> templateId;
  final Value<String> templateJson;
  final Value<String> caliberName;
  final Value<double> caliberMm;
  final Value<int> shotsPerRound;
  final Value<String> scoringRule;
  final Value<String?> weatherNote;
  final Value<String?> clickUnit;
  final Value<double?> clickValue;
  final Value<String?> weaponCode;
  final Value<String?> courseCode;
  final Value<String?> courseSlotsJson;
  final Value<DateTime> createdAt;
  const SessionsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.distanceM = const Value.absent(),
    this.templateId = const Value.absent(),
    this.templateJson = const Value.absent(),
    this.caliberName = const Value.absent(),
    this.caliberMm = const Value.absent(),
    this.shotsPerRound = const Value.absent(),
    this.scoringRule = const Value.absent(),
    this.weatherNote = const Value.absent(),
    this.clickUnit = const Value.absent(),
    this.clickValue = const Value.absent(),
    this.weaponCode = const Value.absent(),
    this.courseCode = const Value.absent(),
    this.courseSlotsJson = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  SessionsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required double distanceM,
    required String templateId,
    required String templateJson,
    required String caliberName,
    required double caliberMm,
    required int shotsPerRound,
    required String scoringRule,
    this.weatherNote = const Value.absent(),
    this.clickUnit = const Value.absent(),
    this.clickValue = const Value.absent(),
    this.weaponCode = const Value.absent(),
    this.courseCode = const Value.absent(),
    this.courseSlotsJson = const Value.absent(),
    this.createdAt = const Value.absent(),
  }) : name = Value(name),
       distanceM = Value(distanceM),
       templateId = Value(templateId),
       templateJson = Value(templateJson),
       caliberName = Value(caliberName),
       caliberMm = Value(caliberMm),
       shotsPerRound = Value(shotsPerRound),
       scoringRule = Value(scoringRule);
  static Insertable<SessionRow> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<double>? distanceM,
    Expression<String>? templateId,
    Expression<String>? templateJson,
    Expression<String>? caliberName,
    Expression<double>? caliberMm,
    Expression<int>? shotsPerRound,
    Expression<String>? scoringRule,
    Expression<String>? weatherNote,
    Expression<String>? clickUnit,
    Expression<double>? clickValue,
    Expression<String>? weaponCode,
    Expression<String>? courseCode,
    Expression<String>? courseSlotsJson,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (distanceM != null) 'distance_m': distanceM,
      if (templateId != null) 'template_id': templateId,
      if (templateJson != null) 'template_json': templateJson,
      if (caliberName != null) 'caliber_name': caliberName,
      if (caliberMm != null) 'caliber_mm': caliberMm,
      if (shotsPerRound != null) 'shots_per_round': shotsPerRound,
      if (scoringRule != null) 'scoring_rule': scoringRule,
      if (weatherNote != null) 'weather_note': weatherNote,
      if (clickUnit != null) 'click_unit': clickUnit,
      if (clickValue != null) 'click_value': clickValue,
      if (weaponCode != null) 'weapon_code': weaponCode,
      if (courseCode != null) 'course_code': courseCode,
      if (courseSlotsJson != null) 'course_slots_json': courseSlotsJson,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  SessionsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<double>? distanceM,
    Value<String>? templateId,
    Value<String>? templateJson,
    Value<String>? caliberName,
    Value<double>? caliberMm,
    Value<int>? shotsPerRound,
    Value<String>? scoringRule,
    Value<String?>? weatherNote,
    Value<String?>? clickUnit,
    Value<double?>? clickValue,
    Value<String?>? weaponCode,
    Value<String?>? courseCode,
    Value<String?>? courseSlotsJson,
    Value<DateTime>? createdAt,
  }) {
    return SessionsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      distanceM: distanceM ?? this.distanceM,
      templateId: templateId ?? this.templateId,
      templateJson: templateJson ?? this.templateJson,
      caliberName: caliberName ?? this.caliberName,
      caliberMm: caliberMm ?? this.caliberMm,
      shotsPerRound: shotsPerRound ?? this.shotsPerRound,
      scoringRule: scoringRule ?? this.scoringRule,
      weatherNote: weatherNote ?? this.weatherNote,
      clickUnit: clickUnit ?? this.clickUnit,
      clickValue: clickValue ?? this.clickValue,
      weaponCode: weaponCode ?? this.weaponCode,
      courseCode: courseCode ?? this.courseCode,
      courseSlotsJson: courseSlotsJson ?? this.courseSlotsJson,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (distanceM.present) {
      map['distance_m'] = Variable<double>(distanceM.value);
    }
    if (templateId.present) {
      map['template_id'] = Variable<String>(templateId.value);
    }
    if (templateJson.present) {
      map['template_json'] = Variable<String>(templateJson.value);
    }
    if (caliberName.present) {
      map['caliber_name'] = Variable<String>(caliberName.value);
    }
    if (caliberMm.present) {
      map['caliber_mm'] = Variable<double>(caliberMm.value);
    }
    if (shotsPerRound.present) {
      map['shots_per_round'] = Variable<int>(shotsPerRound.value);
    }
    if (scoringRule.present) {
      map['scoring_rule'] = Variable<String>(scoringRule.value);
    }
    if (weatherNote.present) {
      map['weather_note'] = Variable<String>(weatherNote.value);
    }
    if (clickUnit.present) {
      map['click_unit'] = Variable<String>(clickUnit.value);
    }
    if (clickValue.present) {
      map['click_value'] = Variable<double>(clickValue.value);
    }
    if (weaponCode.present) {
      map['weapon_code'] = Variable<String>(weaponCode.value);
    }
    if (courseCode.present) {
      map['course_code'] = Variable<String>(courseCode.value);
    }
    if (courseSlotsJson.present) {
      map['course_slots_json'] = Variable<String>(courseSlotsJson.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('distanceM: $distanceM, ')
          ..write('templateId: $templateId, ')
          ..write('templateJson: $templateJson, ')
          ..write('caliberName: $caliberName, ')
          ..write('caliberMm: $caliberMm, ')
          ..write('shotsPerRound: $shotsPerRound, ')
          ..write('scoringRule: $scoringRule, ')
          ..write('weatherNote: $weatherNote, ')
          ..write('clickUnit: $clickUnit, ')
          ..write('clickValue: $clickValue, ')
          ..write('weaponCode: $weaponCode, ')
          ..write('courseCode: $courseCode, ')
          ..write('courseSlotsJson: $courseSlotsJson, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $RoundsTable extends Rounds with TableInfo<$RoundsTable, RoundRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RoundsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES sessions (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _shooterIdMeta = const VerificationMeta(
    'shooterId',
  );
  @override
  late final GeneratedColumn<int> shooterId = GeneratedColumn<int>(
    'shooter_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES shooters (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _roundNumberMeta = const VerificationMeta(
    'roundNumber',
  );
  @override
  late final GeneratedColumn<int> roundNumber = GeneratedColumn<int>(
    'round_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _declaredShotsMeta = const VerificationMeta(
    'declaredShots',
  );
  @override
  late final GeneratedColumn<int> declaredShots = GeneratedColumn<int>(
    'declared_shots',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('DRAFT'),
  );
  static const VerificationMeta _seriesNumberMeta = const VerificationMeta(
    'seriesNumber',
  );
  @override
  late final GeneratedColumn<int> seriesNumber = GeneratedColumn<int>(
    'series_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _targetSheetNumberMeta = const VerificationMeta(
    'targetSheetNumber',
  );
  @override
  late final GeneratedColumn<int> targetSheetNumber = GeneratedColumn<int>(
    'target_sheet_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _targetSlotIndexMeta = const VerificationMeta(
    'targetSlotIndex',
  );
  @override
  late final GeneratedColumn<int> targetSlotIndex = GeneratedColumn<int>(
    'target_slot_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _targetSlotNameMeta = const VerificationMeta(
    'targetSlotName',
  );
  @override
  late final GeneratedColumn<String> targetSlotName = GeneratedColumn<String>(
    'target_slot_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scoringModeMeta = const VerificationMeta(
    'scoringMode',
  );
  @override
  late final GeneratedColumn<String> scoringMode = GeneratedColumn<String>(
    'scoring_mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('RING_5_10'),
  );
  static const VerificationMeta _baselineImagePathMeta = const VerificationMeta(
    'baselineImagePath',
  );
  @override
  late final GeneratedColumn<String> baselineImagePath =
      GeneratedColumn<String>(
        'baseline_image_path',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _afterImagePathMeta = const VerificationMeta(
    'afterImagePath',
  );
  @override
  late final GeneratedColumn<String> afterImagePath = GeneratedColumn<String>(
    'after_image_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rectifiedImagePathMeta =
      const VerificationMeta('rectifiedImagePath');
  @override
  late final GeneratedColumn<String> rectifiedImagePath =
      GeneratedColumn<String>(
        'rectified_image_path',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _markedImagePathMeta = const VerificationMeta(
    'markedImagePath',
  );
  @override
  late final GeneratedColumn<String> markedImagePath = GeneratedColumn<String>(
    'marked_image_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cornersJsonMeta = const VerificationMeta(
    'cornersJson',
  );
  @override
  late final GeneratedColumn<String> cornersJson = GeneratedColumn<String>(
    'corners_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _totalScoreMeta = const VerificationMeta(
    'totalScore',
  );
  @override
  late final GeneratedColumn<int> totalScore = GeneratedColumn<int>(
    'total_score',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _maxScoreMeta = const VerificationMeta(
    'maxScore',
  );
  @override
  late final GeneratedColumn<int> maxScore = GeneratedColumn<int>(
    'max_score',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _mpiXMmMeta = const VerificationMeta('mpiXMm');
  @override
  late final GeneratedColumn<double> mpiXMm = GeneratedColumn<double>(
    'mpi_x_mm',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _mpiYMmMeta = const VerificationMeta('mpiYMm');
  @override
  late final GeneratedColumn<double> mpiYMm = GeneratedColumn<double>(
    'mpi_y_mm',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _extremeSpreadMmMeta = const VerificationMeta(
    'extremeSpreadMm',
  );
  @override
  late final GeneratedColumn<double> extremeSpreadMm = GeneratedColumn<double>(
    'extreme_spread_mm',
    aliasedName,
    true,
    type: DriftSqlType.double,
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
  static const VerificationMeta _verifiedAtMeta = const VerificationMeta(
    'verifiedAt',
  );
  @override
  late final GeneratedColumn<DateTime> verifiedAt = GeneratedColumn<DateTime>(
    'verified_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sessionId,
    shooterId,
    roundNumber,
    declaredShots,
    status,
    seriesNumber,
    targetSheetNumber,
    targetSlotIndex,
    targetSlotName,
    scoringMode,
    baselineImagePath,
    afterImagePath,
    rectifiedImagePath,
    markedImagePath,
    cornersJson,
    totalScore,
    maxScore,
    mpiXMm,
    mpiYMm,
    extremeSpreadMm,
    createdAt,
    verifiedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rounds';
  @override
  VerificationContext validateIntegrity(
    Insertable<RoundRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('shooter_id')) {
      context.handle(
        _shooterIdMeta,
        shooterId.isAcceptableOrUnknown(data['shooter_id']!, _shooterIdMeta),
      );
    }
    if (data.containsKey('round_number')) {
      context.handle(
        _roundNumberMeta,
        roundNumber.isAcceptableOrUnknown(
          data['round_number']!,
          _roundNumberMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_roundNumberMeta);
    }
    if (data.containsKey('declared_shots')) {
      context.handle(
        _declaredShotsMeta,
        declaredShots.isAcceptableOrUnknown(
          data['declared_shots']!,
          _declaredShotsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_declaredShotsMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('series_number')) {
      context.handle(
        _seriesNumberMeta,
        seriesNumber.isAcceptableOrUnknown(
          data['series_number']!,
          _seriesNumberMeta,
        ),
      );
    }
    if (data.containsKey('target_sheet_number')) {
      context.handle(
        _targetSheetNumberMeta,
        targetSheetNumber.isAcceptableOrUnknown(
          data['target_sheet_number']!,
          _targetSheetNumberMeta,
        ),
      );
    }
    if (data.containsKey('target_slot_index')) {
      context.handle(
        _targetSlotIndexMeta,
        targetSlotIndex.isAcceptableOrUnknown(
          data['target_slot_index']!,
          _targetSlotIndexMeta,
        ),
      );
    }
    if (data.containsKey('target_slot_name')) {
      context.handle(
        _targetSlotNameMeta,
        targetSlotName.isAcceptableOrUnknown(
          data['target_slot_name']!,
          _targetSlotNameMeta,
        ),
      );
    }
    if (data.containsKey('scoring_mode')) {
      context.handle(
        _scoringModeMeta,
        scoringMode.isAcceptableOrUnknown(
          data['scoring_mode']!,
          _scoringModeMeta,
        ),
      );
    }
    if (data.containsKey('baseline_image_path')) {
      context.handle(
        _baselineImagePathMeta,
        baselineImagePath.isAcceptableOrUnknown(
          data['baseline_image_path']!,
          _baselineImagePathMeta,
        ),
      );
    }
    if (data.containsKey('after_image_path')) {
      context.handle(
        _afterImagePathMeta,
        afterImagePath.isAcceptableOrUnknown(
          data['after_image_path']!,
          _afterImagePathMeta,
        ),
      );
    }
    if (data.containsKey('rectified_image_path')) {
      context.handle(
        _rectifiedImagePathMeta,
        rectifiedImagePath.isAcceptableOrUnknown(
          data['rectified_image_path']!,
          _rectifiedImagePathMeta,
        ),
      );
    }
    if (data.containsKey('marked_image_path')) {
      context.handle(
        _markedImagePathMeta,
        markedImagePath.isAcceptableOrUnknown(
          data['marked_image_path']!,
          _markedImagePathMeta,
        ),
      );
    }
    if (data.containsKey('corners_json')) {
      context.handle(
        _cornersJsonMeta,
        cornersJson.isAcceptableOrUnknown(
          data['corners_json']!,
          _cornersJsonMeta,
        ),
      );
    }
    if (data.containsKey('total_score')) {
      context.handle(
        _totalScoreMeta,
        totalScore.isAcceptableOrUnknown(data['total_score']!, _totalScoreMeta),
      );
    }
    if (data.containsKey('max_score')) {
      context.handle(
        _maxScoreMeta,
        maxScore.isAcceptableOrUnknown(data['max_score']!, _maxScoreMeta),
      );
    }
    if (data.containsKey('mpi_x_mm')) {
      context.handle(
        _mpiXMmMeta,
        mpiXMm.isAcceptableOrUnknown(data['mpi_x_mm']!, _mpiXMmMeta),
      );
    }
    if (data.containsKey('mpi_y_mm')) {
      context.handle(
        _mpiYMmMeta,
        mpiYMm.isAcceptableOrUnknown(data['mpi_y_mm']!, _mpiYMmMeta),
      );
    }
    if (data.containsKey('extreme_spread_mm')) {
      context.handle(
        _extremeSpreadMmMeta,
        extremeSpreadMm.isAcceptableOrUnknown(
          data['extreme_spread_mm']!,
          _extremeSpreadMmMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('verified_at')) {
      context.handle(
        _verifiedAtMeta,
        verifiedAt.isAcceptableOrUnknown(data['verified_at']!, _verifiedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RoundRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RoundRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}session_id'],
      )!,
      shooterId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}shooter_id'],
      ),
      roundNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}round_number'],
      )!,
      declaredShots: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}declared_shots'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      seriesNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}series_number'],
      )!,
      targetSheetNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_sheet_number'],
      )!,
      targetSlotIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_slot_index'],
      )!,
      targetSlotName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target_slot_name'],
      ),
      scoringMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scoring_mode'],
      )!,
      baselineImagePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}baseline_image_path'],
      ),
      afterImagePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}after_image_path'],
      ),
      rectifiedImagePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rectified_image_path'],
      ),
      markedImagePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}marked_image_path'],
      ),
      cornersJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}corners_json'],
      ),
      totalScore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_score'],
      ),
      maxScore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_score'],
      ),
      mpiXMm: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}mpi_x_mm'],
      ),
      mpiYMm: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}mpi_y_mm'],
      ),
      extremeSpreadMm: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}extreme_spread_mm'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      verifiedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}verified_at'],
      ),
    );
  }

  @override
  $RoundsTable createAlias(String alias) {
    return $RoundsTable(attachedDatabase, alias);
  }
}

class RoundRow extends DataClass implements Insertable<RoundRow> {
  final int id;
  final int sessionId;
  final int? shooterId;
  final int roundNumber;
  final int declaredShots;
  final String status;
  final int seriesNumber;
  final int targetSheetNumber;
  final int targetSlotIndex;
  final String? targetSlotName;
  final String scoringMode;
  final String? baselineImagePath;
  final String? afterImagePath;
  final String? rectifiedImagePath;
  final String? markedImagePath;
  final String? cornersJson;
  final int? totalScore;
  final int? maxScore;
  final double? mpiXMm;
  final double? mpiYMm;
  final double? extremeSpreadMm;
  final DateTime createdAt;
  final DateTime? verifiedAt;
  const RoundRow({
    required this.id,
    required this.sessionId,
    this.shooterId,
    required this.roundNumber,
    required this.declaredShots,
    required this.status,
    required this.seriesNumber,
    required this.targetSheetNumber,
    required this.targetSlotIndex,
    this.targetSlotName,
    required this.scoringMode,
    this.baselineImagePath,
    this.afterImagePath,
    this.rectifiedImagePath,
    this.markedImagePath,
    this.cornersJson,
    this.totalScore,
    this.maxScore,
    this.mpiXMm,
    this.mpiYMm,
    this.extremeSpreadMm,
    required this.createdAt,
    this.verifiedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['session_id'] = Variable<int>(sessionId);
    if (!nullToAbsent || shooterId != null) {
      map['shooter_id'] = Variable<int>(shooterId);
    }
    map['round_number'] = Variable<int>(roundNumber);
    map['declared_shots'] = Variable<int>(declaredShots);
    map['status'] = Variable<String>(status);
    map['series_number'] = Variable<int>(seriesNumber);
    map['target_sheet_number'] = Variable<int>(targetSheetNumber);
    map['target_slot_index'] = Variable<int>(targetSlotIndex);
    if (!nullToAbsent || targetSlotName != null) {
      map['target_slot_name'] = Variable<String>(targetSlotName);
    }
    map['scoring_mode'] = Variable<String>(scoringMode);
    if (!nullToAbsent || baselineImagePath != null) {
      map['baseline_image_path'] = Variable<String>(baselineImagePath);
    }
    if (!nullToAbsent || afterImagePath != null) {
      map['after_image_path'] = Variable<String>(afterImagePath);
    }
    if (!nullToAbsent || rectifiedImagePath != null) {
      map['rectified_image_path'] = Variable<String>(rectifiedImagePath);
    }
    if (!nullToAbsent || markedImagePath != null) {
      map['marked_image_path'] = Variable<String>(markedImagePath);
    }
    if (!nullToAbsent || cornersJson != null) {
      map['corners_json'] = Variable<String>(cornersJson);
    }
    if (!nullToAbsent || totalScore != null) {
      map['total_score'] = Variable<int>(totalScore);
    }
    if (!nullToAbsent || maxScore != null) {
      map['max_score'] = Variable<int>(maxScore);
    }
    if (!nullToAbsent || mpiXMm != null) {
      map['mpi_x_mm'] = Variable<double>(mpiXMm);
    }
    if (!nullToAbsent || mpiYMm != null) {
      map['mpi_y_mm'] = Variable<double>(mpiYMm);
    }
    if (!nullToAbsent || extremeSpreadMm != null) {
      map['extreme_spread_mm'] = Variable<double>(extremeSpreadMm);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || verifiedAt != null) {
      map['verified_at'] = Variable<DateTime>(verifiedAt);
    }
    return map;
  }

  RoundsCompanion toCompanion(bool nullToAbsent) {
    return RoundsCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      shooterId: shooterId == null && nullToAbsent
          ? const Value.absent()
          : Value(shooterId),
      roundNumber: Value(roundNumber),
      declaredShots: Value(declaredShots),
      status: Value(status),
      seriesNumber: Value(seriesNumber),
      targetSheetNumber: Value(targetSheetNumber),
      targetSlotIndex: Value(targetSlotIndex),
      targetSlotName: targetSlotName == null && nullToAbsent
          ? const Value.absent()
          : Value(targetSlotName),
      scoringMode: Value(scoringMode),
      baselineImagePath: baselineImagePath == null && nullToAbsent
          ? const Value.absent()
          : Value(baselineImagePath),
      afterImagePath: afterImagePath == null && nullToAbsent
          ? const Value.absent()
          : Value(afterImagePath),
      rectifiedImagePath: rectifiedImagePath == null && nullToAbsent
          ? const Value.absent()
          : Value(rectifiedImagePath),
      markedImagePath: markedImagePath == null && nullToAbsent
          ? const Value.absent()
          : Value(markedImagePath),
      cornersJson: cornersJson == null && nullToAbsent
          ? const Value.absent()
          : Value(cornersJson),
      totalScore: totalScore == null && nullToAbsent
          ? const Value.absent()
          : Value(totalScore),
      maxScore: maxScore == null && nullToAbsent
          ? const Value.absent()
          : Value(maxScore),
      mpiXMm: mpiXMm == null && nullToAbsent
          ? const Value.absent()
          : Value(mpiXMm),
      mpiYMm: mpiYMm == null && nullToAbsent
          ? const Value.absent()
          : Value(mpiYMm),
      extremeSpreadMm: extremeSpreadMm == null && nullToAbsent
          ? const Value.absent()
          : Value(extremeSpreadMm),
      createdAt: Value(createdAt),
      verifiedAt: verifiedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(verifiedAt),
    );
  }

  factory RoundRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RoundRow(
      id: serializer.fromJson<int>(json['id']),
      sessionId: serializer.fromJson<int>(json['sessionId']),
      shooterId: serializer.fromJson<int?>(json['shooterId']),
      roundNumber: serializer.fromJson<int>(json['roundNumber']),
      declaredShots: serializer.fromJson<int>(json['declaredShots']),
      status: serializer.fromJson<String>(json['status']),
      seriesNumber: serializer.fromJson<int>(json['seriesNumber']),
      targetSheetNumber: serializer.fromJson<int>(json['targetSheetNumber']),
      targetSlotIndex: serializer.fromJson<int>(json['targetSlotIndex']),
      targetSlotName: serializer.fromJson<String?>(json['targetSlotName']),
      scoringMode: serializer.fromJson<String>(json['scoringMode']),
      baselineImagePath: serializer.fromJson<String?>(
        json['baselineImagePath'],
      ),
      afterImagePath: serializer.fromJson<String?>(json['afterImagePath']),
      rectifiedImagePath: serializer.fromJson<String?>(
        json['rectifiedImagePath'],
      ),
      markedImagePath: serializer.fromJson<String?>(json['markedImagePath']),
      cornersJson: serializer.fromJson<String?>(json['cornersJson']),
      totalScore: serializer.fromJson<int?>(json['totalScore']),
      maxScore: serializer.fromJson<int?>(json['maxScore']),
      mpiXMm: serializer.fromJson<double?>(json['mpiXMm']),
      mpiYMm: serializer.fromJson<double?>(json['mpiYMm']),
      extremeSpreadMm: serializer.fromJson<double?>(json['extremeSpreadMm']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      verifiedAt: serializer.fromJson<DateTime?>(json['verifiedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sessionId': serializer.toJson<int>(sessionId),
      'shooterId': serializer.toJson<int?>(shooterId),
      'roundNumber': serializer.toJson<int>(roundNumber),
      'declaredShots': serializer.toJson<int>(declaredShots),
      'status': serializer.toJson<String>(status),
      'seriesNumber': serializer.toJson<int>(seriesNumber),
      'targetSheetNumber': serializer.toJson<int>(targetSheetNumber),
      'targetSlotIndex': serializer.toJson<int>(targetSlotIndex),
      'targetSlotName': serializer.toJson<String?>(targetSlotName),
      'scoringMode': serializer.toJson<String>(scoringMode),
      'baselineImagePath': serializer.toJson<String?>(baselineImagePath),
      'afterImagePath': serializer.toJson<String?>(afterImagePath),
      'rectifiedImagePath': serializer.toJson<String?>(rectifiedImagePath),
      'markedImagePath': serializer.toJson<String?>(markedImagePath),
      'cornersJson': serializer.toJson<String?>(cornersJson),
      'totalScore': serializer.toJson<int?>(totalScore),
      'maxScore': serializer.toJson<int?>(maxScore),
      'mpiXMm': serializer.toJson<double?>(mpiXMm),
      'mpiYMm': serializer.toJson<double?>(mpiYMm),
      'extremeSpreadMm': serializer.toJson<double?>(extremeSpreadMm),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'verifiedAt': serializer.toJson<DateTime?>(verifiedAt),
    };
  }

  RoundRow copyWith({
    int? id,
    int? sessionId,
    Value<int?> shooterId = const Value.absent(),
    int? roundNumber,
    int? declaredShots,
    String? status,
    int? seriesNumber,
    int? targetSheetNumber,
    int? targetSlotIndex,
    Value<String?> targetSlotName = const Value.absent(),
    String? scoringMode,
    Value<String?> baselineImagePath = const Value.absent(),
    Value<String?> afterImagePath = const Value.absent(),
    Value<String?> rectifiedImagePath = const Value.absent(),
    Value<String?> markedImagePath = const Value.absent(),
    Value<String?> cornersJson = const Value.absent(),
    Value<int?> totalScore = const Value.absent(),
    Value<int?> maxScore = const Value.absent(),
    Value<double?> mpiXMm = const Value.absent(),
    Value<double?> mpiYMm = const Value.absent(),
    Value<double?> extremeSpreadMm = const Value.absent(),
    DateTime? createdAt,
    Value<DateTime?> verifiedAt = const Value.absent(),
  }) => RoundRow(
    id: id ?? this.id,
    sessionId: sessionId ?? this.sessionId,
    shooterId: shooterId.present ? shooterId.value : this.shooterId,
    roundNumber: roundNumber ?? this.roundNumber,
    declaredShots: declaredShots ?? this.declaredShots,
    status: status ?? this.status,
    seriesNumber: seriesNumber ?? this.seriesNumber,
    targetSheetNumber: targetSheetNumber ?? this.targetSheetNumber,
    targetSlotIndex: targetSlotIndex ?? this.targetSlotIndex,
    targetSlotName: targetSlotName.present
        ? targetSlotName.value
        : this.targetSlotName,
    scoringMode: scoringMode ?? this.scoringMode,
    baselineImagePath: baselineImagePath.present
        ? baselineImagePath.value
        : this.baselineImagePath,
    afterImagePath: afterImagePath.present
        ? afterImagePath.value
        : this.afterImagePath,
    rectifiedImagePath: rectifiedImagePath.present
        ? rectifiedImagePath.value
        : this.rectifiedImagePath,
    markedImagePath: markedImagePath.present
        ? markedImagePath.value
        : this.markedImagePath,
    cornersJson: cornersJson.present ? cornersJson.value : this.cornersJson,
    totalScore: totalScore.present ? totalScore.value : this.totalScore,
    maxScore: maxScore.present ? maxScore.value : this.maxScore,
    mpiXMm: mpiXMm.present ? mpiXMm.value : this.mpiXMm,
    mpiYMm: mpiYMm.present ? mpiYMm.value : this.mpiYMm,
    extremeSpreadMm: extremeSpreadMm.present
        ? extremeSpreadMm.value
        : this.extremeSpreadMm,
    createdAt: createdAt ?? this.createdAt,
    verifiedAt: verifiedAt.present ? verifiedAt.value : this.verifiedAt,
  );
  RoundRow copyWithCompanion(RoundsCompanion data) {
    return RoundRow(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      shooterId: data.shooterId.present ? data.shooterId.value : this.shooterId,
      roundNumber: data.roundNumber.present
          ? data.roundNumber.value
          : this.roundNumber,
      declaredShots: data.declaredShots.present
          ? data.declaredShots.value
          : this.declaredShots,
      status: data.status.present ? data.status.value : this.status,
      seriesNumber: data.seriesNumber.present
          ? data.seriesNumber.value
          : this.seriesNumber,
      targetSheetNumber: data.targetSheetNumber.present
          ? data.targetSheetNumber.value
          : this.targetSheetNumber,
      targetSlotIndex: data.targetSlotIndex.present
          ? data.targetSlotIndex.value
          : this.targetSlotIndex,
      targetSlotName: data.targetSlotName.present
          ? data.targetSlotName.value
          : this.targetSlotName,
      scoringMode: data.scoringMode.present
          ? data.scoringMode.value
          : this.scoringMode,
      baselineImagePath: data.baselineImagePath.present
          ? data.baselineImagePath.value
          : this.baselineImagePath,
      afterImagePath: data.afterImagePath.present
          ? data.afterImagePath.value
          : this.afterImagePath,
      rectifiedImagePath: data.rectifiedImagePath.present
          ? data.rectifiedImagePath.value
          : this.rectifiedImagePath,
      markedImagePath: data.markedImagePath.present
          ? data.markedImagePath.value
          : this.markedImagePath,
      cornersJson: data.cornersJson.present
          ? data.cornersJson.value
          : this.cornersJson,
      totalScore: data.totalScore.present
          ? data.totalScore.value
          : this.totalScore,
      maxScore: data.maxScore.present ? data.maxScore.value : this.maxScore,
      mpiXMm: data.mpiXMm.present ? data.mpiXMm.value : this.mpiXMm,
      mpiYMm: data.mpiYMm.present ? data.mpiYMm.value : this.mpiYMm,
      extremeSpreadMm: data.extremeSpreadMm.present
          ? data.extremeSpreadMm.value
          : this.extremeSpreadMm,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      verifiedAt: data.verifiedAt.present
          ? data.verifiedAt.value
          : this.verifiedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RoundRow(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('shooterId: $shooterId, ')
          ..write('roundNumber: $roundNumber, ')
          ..write('declaredShots: $declaredShots, ')
          ..write('status: $status, ')
          ..write('seriesNumber: $seriesNumber, ')
          ..write('targetSheetNumber: $targetSheetNumber, ')
          ..write('targetSlotIndex: $targetSlotIndex, ')
          ..write('targetSlotName: $targetSlotName, ')
          ..write('scoringMode: $scoringMode, ')
          ..write('baselineImagePath: $baselineImagePath, ')
          ..write('afterImagePath: $afterImagePath, ')
          ..write('rectifiedImagePath: $rectifiedImagePath, ')
          ..write('markedImagePath: $markedImagePath, ')
          ..write('cornersJson: $cornersJson, ')
          ..write('totalScore: $totalScore, ')
          ..write('maxScore: $maxScore, ')
          ..write('mpiXMm: $mpiXMm, ')
          ..write('mpiYMm: $mpiYMm, ')
          ..write('extremeSpreadMm: $extremeSpreadMm, ')
          ..write('createdAt: $createdAt, ')
          ..write('verifiedAt: $verifiedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    sessionId,
    shooterId,
    roundNumber,
    declaredShots,
    status,
    seriesNumber,
    targetSheetNumber,
    targetSlotIndex,
    targetSlotName,
    scoringMode,
    baselineImagePath,
    afterImagePath,
    rectifiedImagePath,
    markedImagePath,
    cornersJson,
    totalScore,
    maxScore,
    mpiXMm,
    mpiYMm,
    extremeSpreadMm,
    createdAt,
    verifiedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RoundRow &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.shooterId == this.shooterId &&
          other.roundNumber == this.roundNumber &&
          other.declaredShots == this.declaredShots &&
          other.status == this.status &&
          other.seriesNumber == this.seriesNumber &&
          other.targetSheetNumber == this.targetSheetNumber &&
          other.targetSlotIndex == this.targetSlotIndex &&
          other.targetSlotName == this.targetSlotName &&
          other.scoringMode == this.scoringMode &&
          other.baselineImagePath == this.baselineImagePath &&
          other.afterImagePath == this.afterImagePath &&
          other.rectifiedImagePath == this.rectifiedImagePath &&
          other.markedImagePath == this.markedImagePath &&
          other.cornersJson == this.cornersJson &&
          other.totalScore == this.totalScore &&
          other.maxScore == this.maxScore &&
          other.mpiXMm == this.mpiXMm &&
          other.mpiYMm == this.mpiYMm &&
          other.extremeSpreadMm == this.extremeSpreadMm &&
          other.createdAt == this.createdAt &&
          other.verifiedAt == this.verifiedAt);
}

class RoundsCompanion extends UpdateCompanion<RoundRow> {
  final Value<int> id;
  final Value<int> sessionId;
  final Value<int?> shooterId;
  final Value<int> roundNumber;
  final Value<int> declaredShots;
  final Value<String> status;
  final Value<int> seriesNumber;
  final Value<int> targetSheetNumber;
  final Value<int> targetSlotIndex;
  final Value<String?> targetSlotName;
  final Value<String> scoringMode;
  final Value<String?> baselineImagePath;
  final Value<String?> afterImagePath;
  final Value<String?> rectifiedImagePath;
  final Value<String?> markedImagePath;
  final Value<String?> cornersJson;
  final Value<int?> totalScore;
  final Value<int?> maxScore;
  final Value<double?> mpiXMm;
  final Value<double?> mpiYMm;
  final Value<double?> extremeSpreadMm;
  final Value<DateTime> createdAt;
  final Value<DateTime?> verifiedAt;
  const RoundsCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.shooterId = const Value.absent(),
    this.roundNumber = const Value.absent(),
    this.declaredShots = const Value.absent(),
    this.status = const Value.absent(),
    this.seriesNumber = const Value.absent(),
    this.targetSheetNumber = const Value.absent(),
    this.targetSlotIndex = const Value.absent(),
    this.targetSlotName = const Value.absent(),
    this.scoringMode = const Value.absent(),
    this.baselineImagePath = const Value.absent(),
    this.afterImagePath = const Value.absent(),
    this.rectifiedImagePath = const Value.absent(),
    this.markedImagePath = const Value.absent(),
    this.cornersJson = const Value.absent(),
    this.totalScore = const Value.absent(),
    this.maxScore = const Value.absent(),
    this.mpiXMm = const Value.absent(),
    this.mpiYMm = const Value.absent(),
    this.extremeSpreadMm = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.verifiedAt = const Value.absent(),
  });
  RoundsCompanion.insert({
    this.id = const Value.absent(),
    required int sessionId,
    this.shooterId = const Value.absent(),
    required int roundNumber,
    required int declaredShots,
    this.status = const Value.absent(),
    this.seriesNumber = const Value.absent(),
    this.targetSheetNumber = const Value.absent(),
    this.targetSlotIndex = const Value.absent(),
    this.targetSlotName = const Value.absent(),
    this.scoringMode = const Value.absent(),
    this.baselineImagePath = const Value.absent(),
    this.afterImagePath = const Value.absent(),
    this.rectifiedImagePath = const Value.absent(),
    this.markedImagePath = const Value.absent(),
    this.cornersJson = const Value.absent(),
    this.totalScore = const Value.absent(),
    this.maxScore = const Value.absent(),
    this.mpiXMm = const Value.absent(),
    this.mpiYMm = const Value.absent(),
    this.extremeSpreadMm = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.verifiedAt = const Value.absent(),
  }) : sessionId = Value(sessionId),
       roundNumber = Value(roundNumber),
       declaredShots = Value(declaredShots);
  static Insertable<RoundRow> custom({
    Expression<int>? id,
    Expression<int>? sessionId,
    Expression<int>? shooterId,
    Expression<int>? roundNumber,
    Expression<int>? declaredShots,
    Expression<String>? status,
    Expression<int>? seriesNumber,
    Expression<int>? targetSheetNumber,
    Expression<int>? targetSlotIndex,
    Expression<String>? targetSlotName,
    Expression<String>? scoringMode,
    Expression<String>? baselineImagePath,
    Expression<String>? afterImagePath,
    Expression<String>? rectifiedImagePath,
    Expression<String>? markedImagePath,
    Expression<String>? cornersJson,
    Expression<int>? totalScore,
    Expression<int>? maxScore,
    Expression<double>? mpiXMm,
    Expression<double>? mpiYMm,
    Expression<double>? extremeSpreadMm,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? verifiedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (shooterId != null) 'shooter_id': shooterId,
      if (roundNumber != null) 'round_number': roundNumber,
      if (declaredShots != null) 'declared_shots': declaredShots,
      if (status != null) 'status': status,
      if (seriesNumber != null) 'series_number': seriesNumber,
      if (targetSheetNumber != null) 'target_sheet_number': targetSheetNumber,
      if (targetSlotIndex != null) 'target_slot_index': targetSlotIndex,
      if (targetSlotName != null) 'target_slot_name': targetSlotName,
      if (scoringMode != null) 'scoring_mode': scoringMode,
      if (baselineImagePath != null) 'baseline_image_path': baselineImagePath,
      if (afterImagePath != null) 'after_image_path': afterImagePath,
      if (rectifiedImagePath != null)
        'rectified_image_path': rectifiedImagePath,
      if (markedImagePath != null) 'marked_image_path': markedImagePath,
      if (cornersJson != null) 'corners_json': cornersJson,
      if (totalScore != null) 'total_score': totalScore,
      if (maxScore != null) 'max_score': maxScore,
      if (mpiXMm != null) 'mpi_x_mm': mpiXMm,
      if (mpiYMm != null) 'mpi_y_mm': mpiYMm,
      if (extremeSpreadMm != null) 'extreme_spread_mm': extremeSpreadMm,
      if (createdAt != null) 'created_at': createdAt,
      if (verifiedAt != null) 'verified_at': verifiedAt,
    });
  }

  RoundsCompanion copyWith({
    Value<int>? id,
    Value<int>? sessionId,
    Value<int?>? shooterId,
    Value<int>? roundNumber,
    Value<int>? declaredShots,
    Value<String>? status,
    Value<int>? seriesNumber,
    Value<int>? targetSheetNumber,
    Value<int>? targetSlotIndex,
    Value<String?>? targetSlotName,
    Value<String>? scoringMode,
    Value<String?>? baselineImagePath,
    Value<String?>? afterImagePath,
    Value<String?>? rectifiedImagePath,
    Value<String?>? markedImagePath,
    Value<String?>? cornersJson,
    Value<int?>? totalScore,
    Value<int?>? maxScore,
    Value<double?>? mpiXMm,
    Value<double?>? mpiYMm,
    Value<double?>? extremeSpreadMm,
    Value<DateTime>? createdAt,
    Value<DateTime?>? verifiedAt,
  }) {
    return RoundsCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      shooterId: shooterId ?? this.shooterId,
      roundNumber: roundNumber ?? this.roundNumber,
      declaredShots: declaredShots ?? this.declaredShots,
      status: status ?? this.status,
      seriesNumber: seriesNumber ?? this.seriesNumber,
      targetSheetNumber: targetSheetNumber ?? this.targetSheetNumber,
      targetSlotIndex: targetSlotIndex ?? this.targetSlotIndex,
      targetSlotName: targetSlotName ?? this.targetSlotName,
      scoringMode: scoringMode ?? this.scoringMode,
      baselineImagePath: baselineImagePath ?? this.baselineImagePath,
      afterImagePath: afterImagePath ?? this.afterImagePath,
      rectifiedImagePath: rectifiedImagePath ?? this.rectifiedImagePath,
      markedImagePath: markedImagePath ?? this.markedImagePath,
      cornersJson: cornersJson ?? this.cornersJson,
      totalScore: totalScore ?? this.totalScore,
      maxScore: maxScore ?? this.maxScore,
      mpiXMm: mpiXMm ?? this.mpiXMm,
      mpiYMm: mpiYMm ?? this.mpiYMm,
      extremeSpreadMm: extremeSpreadMm ?? this.extremeSpreadMm,
      createdAt: createdAt ?? this.createdAt,
      verifiedAt: verifiedAt ?? this.verifiedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (shooterId.present) {
      map['shooter_id'] = Variable<int>(shooterId.value);
    }
    if (roundNumber.present) {
      map['round_number'] = Variable<int>(roundNumber.value);
    }
    if (declaredShots.present) {
      map['declared_shots'] = Variable<int>(declaredShots.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (seriesNumber.present) {
      map['series_number'] = Variable<int>(seriesNumber.value);
    }
    if (targetSheetNumber.present) {
      map['target_sheet_number'] = Variable<int>(targetSheetNumber.value);
    }
    if (targetSlotIndex.present) {
      map['target_slot_index'] = Variable<int>(targetSlotIndex.value);
    }
    if (targetSlotName.present) {
      map['target_slot_name'] = Variable<String>(targetSlotName.value);
    }
    if (scoringMode.present) {
      map['scoring_mode'] = Variable<String>(scoringMode.value);
    }
    if (baselineImagePath.present) {
      map['baseline_image_path'] = Variable<String>(baselineImagePath.value);
    }
    if (afterImagePath.present) {
      map['after_image_path'] = Variable<String>(afterImagePath.value);
    }
    if (rectifiedImagePath.present) {
      map['rectified_image_path'] = Variable<String>(rectifiedImagePath.value);
    }
    if (markedImagePath.present) {
      map['marked_image_path'] = Variable<String>(markedImagePath.value);
    }
    if (cornersJson.present) {
      map['corners_json'] = Variable<String>(cornersJson.value);
    }
    if (totalScore.present) {
      map['total_score'] = Variable<int>(totalScore.value);
    }
    if (maxScore.present) {
      map['max_score'] = Variable<int>(maxScore.value);
    }
    if (mpiXMm.present) {
      map['mpi_x_mm'] = Variable<double>(mpiXMm.value);
    }
    if (mpiYMm.present) {
      map['mpi_y_mm'] = Variable<double>(mpiYMm.value);
    }
    if (extremeSpreadMm.present) {
      map['extreme_spread_mm'] = Variable<double>(extremeSpreadMm.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (verifiedAt.present) {
      map['verified_at'] = Variable<DateTime>(verifiedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RoundsCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('shooterId: $shooterId, ')
          ..write('roundNumber: $roundNumber, ')
          ..write('declaredShots: $declaredShots, ')
          ..write('status: $status, ')
          ..write('seriesNumber: $seriesNumber, ')
          ..write('targetSheetNumber: $targetSheetNumber, ')
          ..write('targetSlotIndex: $targetSlotIndex, ')
          ..write('targetSlotName: $targetSlotName, ')
          ..write('scoringMode: $scoringMode, ')
          ..write('baselineImagePath: $baselineImagePath, ')
          ..write('afterImagePath: $afterImagePath, ')
          ..write('rectifiedImagePath: $rectifiedImagePath, ')
          ..write('markedImagePath: $markedImagePath, ')
          ..write('cornersJson: $cornersJson, ')
          ..write('totalScore: $totalScore, ')
          ..write('maxScore: $maxScore, ')
          ..write('mpiXMm: $mpiXMm, ')
          ..write('mpiYMm: $mpiYMm, ')
          ..write('extremeSpreadMm: $extremeSpreadMm, ')
          ..write('createdAt: $createdAt, ')
          ..write('verifiedAt: $verifiedAt')
          ..write(')'))
        .toString();
  }
}

class $HolesTable extends Holes with TableInfo<$HolesTable, HoleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HolesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _roundIdMeta = const VerificationMeta(
    'roundId',
  );
  @override
  late final GeneratedColumn<int> roundId = GeneratedColumn<int>(
    'round_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES rounds (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _holeKeyMeta = const VerificationMeta(
    'holeKey',
  );
  @override
  late final GeneratedColumn<String> holeKey = GeneratedColumn<String>(
    'hole_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _orderIndexMeta = const VerificationMeta(
    'orderIndex',
  );
  @override
  late final GeneratedColumn<int> orderIndex = GeneratedColumn<int>(
    'order_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _xMmMeta = const VerificationMeta('xMm');
  @override
  late final GeneratedColumn<double> xMm = GeneratedColumn<double>(
    'x_mm',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _yMmMeta = const VerificationMeta('yMm');
  @override
  late final GeneratedColumn<double> yMm = GeneratedColumn<double>(
    'y_mm',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _confidenceMeta = const VerificationMeta(
    'confidence',
  );
  @override
  late final GeneratedColumn<double> confidence = GeneratedColumn<double>(
    'confidence',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(1.0),
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _flagsMeta = const VerificationMeta('flags');
  @override
  late final GeneratedColumn<String> flags = GeneratedColumn<String>(
    'flags',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _areaMm2Meta = const VerificationMeta(
    'areaMm2',
  );
  @override
  late final GeneratedColumn<double> areaMm2 = GeneratedColumn<double>(
    'area_mm2',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scoreMeta = const VerificationMeta('score');
  @override
  late final GeneratedColumn<int> score = GeneratedColumn<int>(
    'score',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    roundId,
    holeKey,
    orderIndex,
    xMm,
    yMm,
    confidence,
    source,
    flags,
    areaMm2,
    score,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'holes';
  @override
  VerificationContext validateIntegrity(
    Insertable<HoleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('round_id')) {
      context.handle(
        _roundIdMeta,
        roundId.isAcceptableOrUnknown(data['round_id']!, _roundIdMeta),
      );
    } else if (isInserting) {
      context.missing(_roundIdMeta);
    }
    if (data.containsKey('hole_key')) {
      context.handle(
        _holeKeyMeta,
        holeKey.isAcceptableOrUnknown(data['hole_key']!, _holeKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_holeKeyMeta);
    }
    if (data.containsKey('order_index')) {
      context.handle(
        _orderIndexMeta,
        orderIndex.isAcceptableOrUnknown(data['order_index']!, _orderIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_orderIndexMeta);
    }
    if (data.containsKey('x_mm')) {
      context.handle(
        _xMmMeta,
        xMm.isAcceptableOrUnknown(data['x_mm']!, _xMmMeta),
      );
    } else if (isInserting) {
      context.missing(_xMmMeta);
    }
    if (data.containsKey('y_mm')) {
      context.handle(
        _yMmMeta,
        yMm.isAcceptableOrUnknown(data['y_mm']!, _yMmMeta),
      );
    } else if (isInserting) {
      context.missing(_yMmMeta);
    }
    if (data.containsKey('confidence')) {
      context.handle(
        _confidenceMeta,
        confidence.isAcceptableOrUnknown(data['confidence']!, _confidenceMeta),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('flags')) {
      context.handle(
        _flagsMeta,
        flags.isAcceptableOrUnknown(data['flags']!, _flagsMeta),
      );
    }
    if (data.containsKey('area_mm2')) {
      context.handle(
        _areaMm2Meta,
        areaMm2.isAcceptableOrUnknown(data['area_mm2']!, _areaMm2Meta),
      );
    }
    if (data.containsKey('score')) {
      context.handle(
        _scoreMeta,
        score.isAcceptableOrUnknown(data['score']!, _scoreMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  HoleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HoleRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      roundId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}round_id'],
      )!,
      holeKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hole_key'],
      )!,
      orderIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}order_index'],
      )!,
      xMm: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}x_mm'],
      )!,
      yMm: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}y_mm'],
      )!,
      confidence: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}confidence'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      flags: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}flags'],
      )!,
      areaMm2: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}area_mm2'],
      ),
      score: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}score'],
      ),
    );
  }

  @override
  $HolesTable createAlias(String alias) {
    return $HolesTable(attachedDatabase, alias);
  }
}

class HoleRow extends DataClass implements Insertable<HoleRow> {
  final int id;
  final int roundId;
  final String holeKey;
  final int orderIndex;
  final double xMm;
  final double yMm;
  final double confidence;
  final String source;
  final String flags;
  final double? areaMm2;
  final int? score;
  const HoleRow({
    required this.id,
    required this.roundId,
    required this.holeKey,
    required this.orderIndex,
    required this.xMm,
    required this.yMm,
    required this.confidence,
    required this.source,
    required this.flags,
    this.areaMm2,
    this.score,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['round_id'] = Variable<int>(roundId);
    map['hole_key'] = Variable<String>(holeKey);
    map['order_index'] = Variable<int>(orderIndex);
    map['x_mm'] = Variable<double>(xMm);
    map['y_mm'] = Variable<double>(yMm);
    map['confidence'] = Variable<double>(confidence);
    map['source'] = Variable<String>(source);
    map['flags'] = Variable<String>(flags);
    if (!nullToAbsent || areaMm2 != null) {
      map['area_mm2'] = Variable<double>(areaMm2);
    }
    if (!nullToAbsent || score != null) {
      map['score'] = Variable<int>(score);
    }
    return map;
  }

  HolesCompanion toCompanion(bool nullToAbsent) {
    return HolesCompanion(
      id: Value(id),
      roundId: Value(roundId),
      holeKey: Value(holeKey),
      orderIndex: Value(orderIndex),
      xMm: Value(xMm),
      yMm: Value(yMm),
      confidence: Value(confidence),
      source: Value(source),
      flags: Value(flags),
      areaMm2: areaMm2 == null && nullToAbsent
          ? const Value.absent()
          : Value(areaMm2),
      score: score == null && nullToAbsent
          ? const Value.absent()
          : Value(score),
    );
  }

  factory HoleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HoleRow(
      id: serializer.fromJson<int>(json['id']),
      roundId: serializer.fromJson<int>(json['roundId']),
      holeKey: serializer.fromJson<String>(json['holeKey']),
      orderIndex: serializer.fromJson<int>(json['orderIndex']),
      xMm: serializer.fromJson<double>(json['xMm']),
      yMm: serializer.fromJson<double>(json['yMm']),
      confidence: serializer.fromJson<double>(json['confidence']),
      source: serializer.fromJson<String>(json['source']),
      flags: serializer.fromJson<String>(json['flags']),
      areaMm2: serializer.fromJson<double?>(json['areaMm2']),
      score: serializer.fromJson<int?>(json['score']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'roundId': serializer.toJson<int>(roundId),
      'holeKey': serializer.toJson<String>(holeKey),
      'orderIndex': serializer.toJson<int>(orderIndex),
      'xMm': serializer.toJson<double>(xMm),
      'yMm': serializer.toJson<double>(yMm),
      'confidence': serializer.toJson<double>(confidence),
      'source': serializer.toJson<String>(source),
      'flags': serializer.toJson<String>(flags),
      'areaMm2': serializer.toJson<double?>(areaMm2),
      'score': serializer.toJson<int?>(score),
    };
  }

  HoleRow copyWith({
    int? id,
    int? roundId,
    String? holeKey,
    int? orderIndex,
    double? xMm,
    double? yMm,
    double? confidence,
    String? source,
    String? flags,
    Value<double?> areaMm2 = const Value.absent(),
    Value<int?> score = const Value.absent(),
  }) => HoleRow(
    id: id ?? this.id,
    roundId: roundId ?? this.roundId,
    holeKey: holeKey ?? this.holeKey,
    orderIndex: orderIndex ?? this.orderIndex,
    xMm: xMm ?? this.xMm,
    yMm: yMm ?? this.yMm,
    confidence: confidence ?? this.confidence,
    source: source ?? this.source,
    flags: flags ?? this.flags,
    areaMm2: areaMm2.present ? areaMm2.value : this.areaMm2,
    score: score.present ? score.value : this.score,
  );
  HoleRow copyWithCompanion(HolesCompanion data) {
    return HoleRow(
      id: data.id.present ? data.id.value : this.id,
      roundId: data.roundId.present ? data.roundId.value : this.roundId,
      holeKey: data.holeKey.present ? data.holeKey.value : this.holeKey,
      orderIndex: data.orderIndex.present
          ? data.orderIndex.value
          : this.orderIndex,
      xMm: data.xMm.present ? data.xMm.value : this.xMm,
      yMm: data.yMm.present ? data.yMm.value : this.yMm,
      confidence: data.confidence.present
          ? data.confidence.value
          : this.confidence,
      source: data.source.present ? data.source.value : this.source,
      flags: data.flags.present ? data.flags.value : this.flags,
      areaMm2: data.areaMm2.present ? data.areaMm2.value : this.areaMm2,
      score: data.score.present ? data.score.value : this.score,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HoleRow(')
          ..write('id: $id, ')
          ..write('roundId: $roundId, ')
          ..write('holeKey: $holeKey, ')
          ..write('orderIndex: $orderIndex, ')
          ..write('xMm: $xMm, ')
          ..write('yMm: $yMm, ')
          ..write('confidence: $confidence, ')
          ..write('source: $source, ')
          ..write('flags: $flags, ')
          ..write('areaMm2: $areaMm2, ')
          ..write('score: $score')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    roundId,
    holeKey,
    orderIndex,
    xMm,
    yMm,
    confidence,
    source,
    flags,
    areaMm2,
    score,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HoleRow &&
          other.id == this.id &&
          other.roundId == this.roundId &&
          other.holeKey == this.holeKey &&
          other.orderIndex == this.orderIndex &&
          other.xMm == this.xMm &&
          other.yMm == this.yMm &&
          other.confidence == this.confidence &&
          other.source == this.source &&
          other.flags == this.flags &&
          other.areaMm2 == this.areaMm2 &&
          other.score == this.score);
}

class HolesCompanion extends UpdateCompanion<HoleRow> {
  final Value<int> id;
  final Value<int> roundId;
  final Value<String> holeKey;
  final Value<int> orderIndex;
  final Value<double> xMm;
  final Value<double> yMm;
  final Value<double> confidence;
  final Value<String> source;
  final Value<String> flags;
  final Value<double?> areaMm2;
  final Value<int?> score;
  const HolesCompanion({
    this.id = const Value.absent(),
    this.roundId = const Value.absent(),
    this.holeKey = const Value.absent(),
    this.orderIndex = const Value.absent(),
    this.xMm = const Value.absent(),
    this.yMm = const Value.absent(),
    this.confidence = const Value.absent(),
    this.source = const Value.absent(),
    this.flags = const Value.absent(),
    this.areaMm2 = const Value.absent(),
    this.score = const Value.absent(),
  });
  HolesCompanion.insert({
    this.id = const Value.absent(),
    required int roundId,
    required String holeKey,
    required int orderIndex,
    required double xMm,
    required double yMm,
    this.confidence = const Value.absent(),
    required String source,
    this.flags = const Value.absent(),
    this.areaMm2 = const Value.absent(),
    this.score = const Value.absent(),
  }) : roundId = Value(roundId),
       holeKey = Value(holeKey),
       orderIndex = Value(orderIndex),
       xMm = Value(xMm),
       yMm = Value(yMm),
       source = Value(source);
  static Insertable<HoleRow> custom({
    Expression<int>? id,
    Expression<int>? roundId,
    Expression<String>? holeKey,
    Expression<int>? orderIndex,
    Expression<double>? xMm,
    Expression<double>? yMm,
    Expression<double>? confidence,
    Expression<String>? source,
    Expression<String>? flags,
    Expression<double>? areaMm2,
    Expression<int>? score,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (roundId != null) 'round_id': roundId,
      if (holeKey != null) 'hole_key': holeKey,
      if (orderIndex != null) 'order_index': orderIndex,
      if (xMm != null) 'x_mm': xMm,
      if (yMm != null) 'y_mm': yMm,
      if (confidence != null) 'confidence': confidence,
      if (source != null) 'source': source,
      if (flags != null) 'flags': flags,
      if (areaMm2 != null) 'area_mm2': areaMm2,
      if (score != null) 'score': score,
    });
  }

  HolesCompanion copyWith({
    Value<int>? id,
    Value<int>? roundId,
    Value<String>? holeKey,
    Value<int>? orderIndex,
    Value<double>? xMm,
    Value<double>? yMm,
    Value<double>? confidence,
    Value<String>? source,
    Value<String>? flags,
    Value<double?>? areaMm2,
    Value<int?>? score,
  }) {
    return HolesCompanion(
      id: id ?? this.id,
      roundId: roundId ?? this.roundId,
      holeKey: holeKey ?? this.holeKey,
      orderIndex: orderIndex ?? this.orderIndex,
      xMm: xMm ?? this.xMm,
      yMm: yMm ?? this.yMm,
      confidence: confidence ?? this.confidence,
      source: source ?? this.source,
      flags: flags ?? this.flags,
      areaMm2: areaMm2 ?? this.areaMm2,
      score: score ?? this.score,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (roundId.present) {
      map['round_id'] = Variable<int>(roundId.value);
    }
    if (holeKey.present) {
      map['hole_key'] = Variable<String>(holeKey.value);
    }
    if (orderIndex.present) {
      map['order_index'] = Variable<int>(orderIndex.value);
    }
    if (xMm.present) {
      map['x_mm'] = Variable<double>(xMm.value);
    }
    if (yMm.present) {
      map['y_mm'] = Variable<double>(yMm.value);
    }
    if (confidence.present) {
      map['confidence'] = Variable<double>(confidence.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (flags.present) {
      map['flags'] = Variable<String>(flags.value);
    }
    if (areaMm2.present) {
      map['area_mm2'] = Variable<double>(areaMm2.value);
    }
    if (score.present) {
      map['score'] = Variable<int>(score.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HolesCompanion(')
          ..write('id: $id, ')
          ..write('roundId: $roundId, ')
          ..write('holeKey: $holeKey, ')
          ..write('orderIndex: $orderIndex, ')
          ..write('xMm: $xMm, ')
          ..write('yMm: $yMm, ')
          ..write('confidence: $confidence, ')
          ..write('source: $source, ')
          ..write('flags: $flags, ')
          ..write('areaMm2: $areaMm2, ')
          ..write('score: $score')
          ..write(')'))
        .toString();
  }
}

class $CustomTemplatesTable extends CustomTemplates
    with TableInfo<$CustomTemplatesTable, CustomTemplateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CustomTemplatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _jsonMeta = const VerificationMeta('json');
  @override
  late final GeneratedColumn<String> json = GeneratedColumn<String>(
    'json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  List<GeneratedColumn> get $columns => [id, json, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'custom_templates';
  @override
  VerificationContext validateIntegrity(
    Insertable<CustomTemplateRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('json')) {
      context.handle(
        _jsonMeta,
        json.isAcceptableOrUnknown(data['json']!, _jsonMeta),
      );
    } else if (isInserting) {
      context.missing(_jsonMeta);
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
  CustomTemplateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CustomTemplateRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      json: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}json'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $CustomTemplatesTable createAlias(String alias) {
    return $CustomTemplatesTable(attachedDatabase, alias);
  }
}

class CustomTemplateRow extends DataClass
    implements Insertable<CustomTemplateRow> {
  final String id;
  final String json;
  final DateTime updatedAt;
  const CustomTemplateRow({
    required this.id,
    required this.json,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['json'] = Variable<String>(json);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  CustomTemplatesCompanion toCompanion(bool nullToAbsent) {
    return CustomTemplatesCompanion(
      id: Value(id),
      json: Value(json),
      updatedAt: Value(updatedAt),
    );
  }

  factory CustomTemplateRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CustomTemplateRow(
      id: serializer.fromJson<String>(json['id']),
      json: serializer.fromJson<String>(json['json']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'json': serializer.toJson<String>(json),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  CustomTemplateRow copyWith({String? id, String? json, DateTime? updatedAt}) =>
      CustomTemplateRow(
        id: id ?? this.id,
        json: json ?? this.json,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  CustomTemplateRow copyWithCompanion(CustomTemplatesCompanion data) {
    return CustomTemplateRow(
      id: data.id.present ? data.id.value : this.id,
      json: data.json.present ? data.json.value : this.json,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CustomTemplateRow(')
          ..write('id: $id, ')
          ..write('json: $json, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, json, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CustomTemplateRow &&
          other.id == this.id &&
          other.json == this.json &&
          other.updatedAt == this.updatedAt);
}

class CustomTemplatesCompanion extends UpdateCompanion<CustomTemplateRow> {
  final Value<String> id;
  final Value<String> json;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const CustomTemplatesCompanion({
    this.id = const Value.absent(),
    this.json = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CustomTemplatesCompanion.insert({
    required String id,
    required String json,
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       json = Value(json);
  static Insertable<CustomTemplateRow> custom({
    Expression<String>? id,
    Expression<String>? json,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (json != null) 'json': json,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CustomTemplatesCompanion copyWith({
    Value<String>? id,
    Value<String>? json,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return CustomTemplatesCompanion(
      id: id ?? this.id,
      json: json ?? this.json,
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
    if (json.present) {
      map['json'] = Variable<String>(json.value);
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
    return (StringBuffer('CustomTemplatesCompanion(')
          ..write('id: $id, ')
          ..write('json: $json, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ShootersTable shooters = $ShootersTable(this);
  late final $SessionsTable sessions = $SessionsTable(this);
  late final $RoundsTable rounds = $RoundsTable(this);
  late final $HolesTable holes = $HolesTable(this);
  late final $CustomTemplatesTable customTemplates = $CustomTemplatesTable(
    this,
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    shooters,
    sessions,
    rounds,
    holes,
    customTemplates,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'sessions',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('rounds', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'shooters',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('rounds', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'rounds',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('holes', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$ShootersTableCreateCompanionBuilder = ShootersCompanion Function({
  Value<int> id,
  required String code,
  required String fullName,
  Value<String?> rank,
  Value<String?> unit,
  Value<DateTime> createdAt,
});
typedef $$ShootersTableUpdateCompanionBuilder = ShootersCompanion Function({
  Value<int> id,
  Value<String> code,
  Value<String> fullName,
  Value<String?> rank,
  Value<String?> unit,
  Value<DateTime> createdAt,
});

final class $$ShootersTableReferences
    extends BaseReferences<_$AppDatabase, $ShootersTable, ShooterRow> {
  $$ShootersTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$RoundsTable, List<RoundRow>> _roundsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.rounds,
    aliasName: 'shooters__id__rounds__shooter_id',
  );

  $$RoundsTableProcessedTableManager get roundsRefs {
    final manager = $$RoundsTableTableManager(
      $_db,
      $_db.rounds,
    ).filter((f) => f.shooterId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_roundsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ShootersTableFilterComposer
    extends Composer<_$AppDatabase, $ShootersTable> {
  $$ShootersTableFilterComposer({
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

  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fullName => $composableBuilder(
    column: $table.fullName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rank => $composableBuilder(
    column: $table.rank,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> roundsRefs(
    Expression<bool> Function($$RoundsTableFilterComposer f) f,
  ) {
    final $$RoundsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.rounds,
      getReferencedColumn: (t) => t.shooterId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoundsTableFilterComposer(
            $db: $db,
            $table: $db.rounds,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ShootersTableOrderingComposer
    extends Composer<_$AppDatabase, $ShootersTable> {
  $$ShootersTableOrderingComposer({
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

  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fullName => $composableBuilder(
    column: $table.fullName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rank => $composableBuilder(
    column: $table.rank,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ShootersTableAnnotationComposer
    extends Composer<_$AppDatabase, $ShootersTable> {
  $$ShootersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get fullName =>
      $composableBuilder(column: $table.fullName, builder: (column) => column);

  GeneratedColumn<String> get rank =>
      $composableBuilder(column: $table.rank, builder: (column) => column);

  GeneratedColumn<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  Expression<T> roundsRefs<T extends Object>(
    Expression<T> Function($$RoundsTableAnnotationComposer a) f,
  ) {
    final $$RoundsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.rounds,
      getReferencedColumn: (t) => t.shooterId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoundsTableAnnotationComposer(
            $db: $db,
            $table: $db.rounds,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ShootersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ShootersTable,
          ShooterRow,
          $$ShootersTableFilterComposer,
          $$ShootersTableOrderingComposer,
          $$ShootersTableAnnotationComposer,
          $$ShootersTableCreateCompanionBuilder,
          $$ShootersTableUpdateCompanionBuilder,
          (ShooterRow, $$ShootersTableReferences),
          ShooterRow,
          PrefetchHooks Function({bool roundsRefs})
        > {
  $$ShootersTableTableManager(_$AppDatabase db, $ShootersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShootersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShootersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShootersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> code = const Value.absent(),
                Value<String> fullName = const Value.absent(),
                Value<String?> rank = const Value.absent(),
                Value<String?> unit = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => ShootersCompanion(
                id: id,
                code: code,
                fullName: fullName,
                rank: rank,
                unit: unit,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String code,
                required String fullName,
                Value<String?> rank = const Value.absent(),
                Value<String?> unit = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => ShootersCompanion.insert(
                id: id,
                code: code,
                fullName: fullName,
                rank: rank,
                unit: unit,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ShootersTable, ShooterRow>(table),
                  $$ShootersTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({roundsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (roundsRefs) db.rounds],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (roundsRefs)
                    await $_getPrefetchedDataByColumns<
                      ShooterRow,
                      $ShootersTable,
                      RoundRow,
                      $RoundsTable
                    >(
                      currentTable: table,
                      referencedTable: $$ShootersTableReferences
                          ._roundsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$ShootersTableReferences(db, table, p0).roundsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'shooter_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$ShootersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ShootersTable,
      ShooterRow,
      $$ShootersTableFilterComposer,
      $$ShootersTableOrderingComposer,
      $$ShootersTableAnnotationComposer,
      $$ShootersTableCreateCompanionBuilder,
      $$ShootersTableUpdateCompanionBuilder,
      (ShooterRow, $$ShootersTableReferences),
      ShooterRow,
      PrefetchHooks Function({bool roundsRefs})
    >;
typedef $$SessionsTableCreateCompanionBuilder = SessionsCompanion Function({
  Value<int> id,
  required String name,
  required double distanceM,
  required String templateId,
  required String templateJson,
  required String caliberName,
  required double caliberMm,
  required int shotsPerRound,
  required String scoringRule,
  Value<String?> weatherNote,
  Value<String?> clickUnit,
  Value<double?> clickValue,
  Value<String?> weaponCode,
  Value<String?> courseCode,
  Value<String?> courseSlotsJson,
  Value<DateTime> createdAt,
});
typedef $$SessionsTableUpdateCompanionBuilder = SessionsCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<double> distanceM,
  Value<String> templateId,
  Value<String> templateJson,
  Value<String> caliberName,
  Value<double> caliberMm,
  Value<int> shotsPerRound,
  Value<String> scoringRule,
  Value<String?> weatherNote,
  Value<String?> clickUnit,
  Value<double?> clickValue,
  Value<String?> weaponCode,
  Value<String?> courseCode,
  Value<String?> courseSlotsJson,
  Value<DateTime> createdAt,
});

final class $$SessionsTableReferences
    extends BaseReferences<_$AppDatabase, $SessionsTable, SessionRow> {
  $$SessionsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$RoundsTable, List<RoundRow>> _roundsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.rounds,
    aliasName: 'sessions__id__rounds__session_id',
  );

  $$RoundsTableProcessedTableManager get roundsRefs {
    final manager = $$RoundsTableTableManager(
      $_db,
      $_db.rounds,
    ).filter((f) => f.sessionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_roundsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SessionsTableFilterComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableFilterComposer({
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

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get distanceM => $composableBuilder(
    column: $table.distanceM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get templateId => $composableBuilder(
    column: $table.templateId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get templateJson => $composableBuilder(
    column: $table.templateJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get caliberName => $composableBuilder(
    column: $table.caliberName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get caliberMm => $composableBuilder(
    column: $table.caliberMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get shotsPerRound => $composableBuilder(
    column: $table.shotsPerRound,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scoringRule => $composableBuilder(
    column: $table.scoringRule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get weatherNote => $composableBuilder(
    column: $table.weatherNote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get clickUnit => $composableBuilder(
    column: $table.clickUnit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get clickValue => $composableBuilder(
    column: $table.clickValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get weaponCode => $composableBuilder(
    column: $table.weaponCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get courseCode => $composableBuilder(
    column: $table.courseCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get courseSlotsJson => $composableBuilder(
    column: $table.courseSlotsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> roundsRefs(
    Expression<bool> Function($$RoundsTableFilterComposer f) f,
  ) {
    final $$RoundsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.rounds,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoundsTableFilterComposer(
            $db: $db,
            $table: $db.rounds,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableOrderingComposer({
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

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get distanceM => $composableBuilder(
    column: $table.distanceM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get templateId => $composableBuilder(
    column: $table.templateId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get templateJson => $composableBuilder(
    column: $table.templateJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get caliberName => $composableBuilder(
    column: $table.caliberName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get caliberMm => $composableBuilder(
    column: $table.caliberMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get shotsPerRound => $composableBuilder(
    column: $table.shotsPerRound,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scoringRule => $composableBuilder(
    column: $table.scoringRule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get weatherNote => $composableBuilder(
    column: $table.weatherNote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get clickUnit => $composableBuilder(
    column: $table.clickUnit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get clickValue => $composableBuilder(
    column: $table.clickValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get weaponCode => $composableBuilder(
    column: $table.weaponCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get courseCode => $composableBuilder(
    column: $table.courseCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get courseSlotsJson => $composableBuilder(
    column: $table.courseSlotsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<double> get distanceM =>
      $composableBuilder(column: $table.distanceM, builder: (column) => column);

  GeneratedColumn<String> get templateId => $composableBuilder(
    column: $table.templateId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get templateJson => $composableBuilder(
    column: $table.templateJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get caliberName => $composableBuilder(
    column: $table.caliberName,
    builder: (column) => column,
  );

  GeneratedColumn<double> get caliberMm =>
      $composableBuilder(column: $table.caliberMm, builder: (column) => column);

  GeneratedColumn<int> get shotsPerRound => $composableBuilder(
    column: $table.shotsPerRound,
    builder: (column) => column,
  );

  GeneratedColumn<String> get scoringRule => $composableBuilder(
    column: $table.scoringRule,
    builder: (column) => column,
  );

  GeneratedColumn<String> get weatherNote => $composableBuilder(
    column: $table.weatherNote,
    builder: (column) => column,
  );

  GeneratedColumn<String> get clickUnit =>
      $composableBuilder(column: $table.clickUnit, builder: (column) => column);

  GeneratedColumn<double> get clickValue => $composableBuilder(
    column: $table.clickValue,
    builder: (column) => column,
  );

  GeneratedColumn<String> get weaponCode => $composableBuilder(
    column: $table.weaponCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get courseCode => $composableBuilder(
    column: $table.courseCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get courseSlotsJson => $composableBuilder(
    column: $table.courseSlotsJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  Expression<T> roundsRefs<T extends Object>(
    Expression<T> Function($$RoundsTableAnnotationComposer a) f,
  ) {
    final $$RoundsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.rounds,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoundsTableAnnotationComposer(
            $db: $db,
            $table: $db.rounds,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SessionsTable,
          SessionRow,
          $$SessionsTableFilterComposer,
          $$SessionsTableOrderingComposer,
          $$SessionsTableAnnotationComposer,
          $$SessionsTableCreateCompanionBuilder,
          $$SessionsTableUpdateCompanionBuilder,
          (SessionRow, $$SessionsTableReferences),
          SessionRow,
          PrefetchHooks Function({bool roundsRefs})
        > {
  $$SessionsTableTableManager(_$AppDatabase db, $SessionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<double> distanceM = const Value.absent(),
                Value<String> templateId = const Value.absent(),
                Value<String> templateJson = const Value.absent(),
                Value<String> caliberName = const Value.absent(),
                Value<double> caliberMm = const Value.absent(),
                Value<int> shotsPerRound = const Value.absent(),
                Value<String> scoringRule = const Value.absent(),
                Value<String?> weatherNote = const Value.absent(),
                Value<String?> clickUnit = const Value.absent(),
                Value<double?> clickValue = const Value.absent(),
                Value<String?> weaponCode = const Value.absent(),
                Value<String?> courseCode = const Value.absent(),
                Value<String?> courseSlotsJson = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => SessionsCompanion(
                id: id,
                name: name,
                distanceM: distanceM,
                templateId: templateId,
                templateJson: templateJson,
                caliberName: caliberName,
                caliberMm: caliberMm,
                shotsPerRound: shotsPerRound,
                scoringRule: scoringRule,
                weatherNote: weatherNote,
                clickUnit: clickUnit,
                clickValue: clickValue,
                weaponCode: weaponCode,
                courseCode: courseCode,
                courseSlotsJson: courseSlotsJson,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                required double distanceM,
                required String templateId,
                required String templateJson,
                required String caliberName,
                required double caliberMm,
                required int shotsPerRound,
                required String scoringRule,
                Value<String?> weatherNote = const Value.absent(),
                Value<String?> clickUnit = const Value.absent(),
                Value<double?> clickValue = const Value.absent(),
                Value<String?> weaponCode = const Value.absent(),
                Value<String?> courseCode = const Value.absent(),
                Value<String?> courseSlotsJson = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => SessionsCompanion.insert(
                id: id,
                name: name,
                distanceM: distanceM,
                templateId: templateId,
                templateJson: templateJson,
                caliberName: caliberName,
                caliberMm: caliberMm,
                shotsPerRound: shotsPerRound,
                scoringRule: scoringRule,
                weatherNote: weatherNote,
                clickUnit: clickUnit,
                clickValue: clickValue,
                weaponCode: weaponCode,
                courseCode: courseCode,
                courseSlotsJson: courseSlotsJson,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SessionsTable, SessionRow>(table),
                  $$SessionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({roundsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (roundsRefs) db.rounds],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (roundsRefs)
                    await $_getPrefetchedDataByColumns<
                      SessionRow,
                      $SessionsTable,
                      RoundRow,
                      $RoundsTable
                    >(
                      currentTable: table,
                      referencedTable: $$SessionsTableReferences
                          ._roundsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$SessionsTableReferences(db, table, p0).roundsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'session_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$SessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SessionsTable,
      SessionRow,
      $$SessionsTableFilterComposer,
      $$SessionsTableOrderingComposer,
      $$SessionsTableAnnotationComposer,
      $$SessionsTableCreateCompanionBuilder,
      $$SessionsTableUpdateCompanionBuilder,
      (SessionRow, $$SessionsTableReferences),
      SessionRow,
      PrefetchHooks Function({bool roundsRefs})
    >;
typedef $$RoundsTableCreateCompanionBuilder = RoundsCompanion Function({
  Value<int> id,
  required int sessionId,
  Value<int?> shooterId,
  required int roundNumber,
  required int declaredShots,
  Value<String> status,
  Value<int> seriesNumber,
  Value<int> targetSheetNumber,
  Value<int> targetSlotIndex,
  Value<String?> targetSlotName,
  Value<String> scoringMode,
  Value<String?> baselineImagePath,
  Value<String?> afterImagePath,
  Value<String?> rectifiedImagePath,
  Value<String?> markedImagePath,
  Value<String?> cornersJson,
  Value<int?> totalScore,
  Value<int?> maxScore,
  Value<double?> mpiXMm,
  Value<double?> mpiYMm,
  Value<double?> extremeSpreadMm,
  Value<DateTime> createdAt,
  Value<DateTime?> verifiedAt,
});
typedef $$RoundsTableUpdateCompanionBuilder = RoundsCompanion Function({
  Value<int> id,
  Value<int> sessionId,
  Value<int?> shooterId,
  Value<int> roundNumber,
  Value<int> declaredShots,
  Value<String> status,
  Value<int> seriesNumber,
  Value<int> targetSheetNumber,
  Value<int> targetSlotIndex,
  Value<String?> targetSlotName,
  Value<String> scoringMode,
  Value<String?> baselineImagePath,
  Value<String?> afterImagePath,
  Value<String?> rectifiedImagePath,
  Value<String?> markedImagePath,
  Value<String?> cornersJson,
  Value<int?> totalScore,
  Value<int?> maxScore,
  Value<double?> mpiXMm,
  Value<double?> mpiYMm,
  Value<double?> extremeSpreadMm,
  Value<DateTime> createdAt,
  Value<DateTime?> verifiedAt,
});

final class $$RoundsTableReferences
    extends BaseReferences<_$AppDatabase, $RoundsTable, RoundRow> {
  $$RoundsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SessionsTable _sessionIdTable(_$AppDatabase db) =>
      db.sessions.createAlias('rounds__session_id__sessions__id');

  $$SessionsTableProcessedTableManager get sessionId {
    final $_column = $_itemColumn<int>('session_id')!;

    final manager = $$SessionsTableTableManager(
      $_db,
      $_db.sessions,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $ShootersTable _shooterIdTable(_$AppDatabase db) =>
      db.shooters.createAlias('rounds__shooter_id__shooters__id');

  $$ShootersTableProcessedTableManager? get shooterId {
    final $_column = $_itemColumn<int>('shooter_id');
    if ($_column == null) return null;
    final manager = $$ShootersTableTableManager(
      $_db,
      $_db.shooters,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_shooterIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$HolesTable, List<HoleRow>> _holesRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.holes,
    aliasName: 'rounds__id__holes__round_id',
  );

  $$HolesTableProcessedTableManager get holesRefs {
    final manager = $$HolesTableTableManager(
      $_db,
      $_db.holes,
    ).filter((f) => f.roundId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_holesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$RoundsTableFilterComposer
    extends Composer<_$AppDatabase, $RoundsTable> {
  $$RoundsTableFilterComposer({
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

  ColumnFilters<int> get roundNumber => $composableBuilder(
    column: $table.roundNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get declaredShots => $composableBuilder(
    column: $table.declaredShots,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seriesNumber => $composableBuilder(
    column: $table.seriesNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetSheetNumber => $composableBuilder(
    column: $table.targetSheetNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetSlotIndex => $composableBuilder(
    column: $table.targetSlotIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get targetSlotName => $composableBuilder(
    column: $table.targetSlotName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scoringMode => $composableBuilder(
    column: $table.scoringMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get baselineImagePath => $composableBuilder(
    column: $table.baselineImagePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get afterImagePath => $composableBuilder(
    column: $table.afterImagePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rectifiedImagePath => $composableBuilder(
    column: $table.rectifiedImagePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get markedImagePath => $composableBuilder(
    column: $table.markedImagePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cornersJson => $composableBuilder(
    column: $table.cornersJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalScore => $composableBuilder(
    column: $table.totalScore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maxScore => $composableBuilder(
    column: $table.maxScore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get mpiXMm => $composableBuilder(
    column: $table.mpiXMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get mpiYMm => $composableBuilder(
    column: $table.mpiYMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get extremeSpreadMm => $composableBuilder(
    column: $table.extremeSpreadMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get verifiedAt => $composableBuilder(
    column: $table.verifiedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$SessionsTableFilterComposer get sessionId {
    final $$SessionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionsTableFilterComposer(
            $db: $db,
            $table: $db.sessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ShootersTableFilterComposer get shooterId {
    final $$ShootersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.shooterId,
      referencedTable: $db.shooters,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ShootersTableFilterComposer(
            $db: $db,
            $table: $db.shooters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> holesRefs(
    Expression<bool> Function($$HolesTableFilterComposer f) f,
  ) {
    final $$HolesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.holes,
      getReferencedColumn: (t) => t.roundId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HolesTableFilterComposer(
            $db: $db,
            $table: $db.holes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RoundsTableOrderingComposer
    extends Composer<_$AppDatabase, $RoundsTable> {
  $$RoundsTableOrderingComposer({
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

  ColumnOrderings<int> get roundNumber => $composableBuilder(
    column: $table.roundNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get declaredShots => $composableBuilder(
    column: $table.declaredShots,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seriesNumber => $composableBuilder(
    column: $table.seriesNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetSheetNumber => $composableBuilder(
    column: $table.targetSheetNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetSlotIndex => $composableBuilder(
    column: $table.targetSlotIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get targetSlotName => $composableBuilder(
    column: $table.targetSlotName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scoringMode => $composableBuilder(
    column: $table.scoringMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get baselineImagePath => $composableBuilder(
    column: $table.baselineImagePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get afterImagePath => $composableBuilder(
    column: $table.afterImagePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rectifiedImagePath => $composableBuilder(
    column: $table.rectifiedImagePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get markedImagePath => $composableBuilder(
    column: $table.markedImagePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cornersJson => $composableBuilder(
    column: $table.cornersJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalScore => $composableBuilder(
    column: $table.totalScore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maxScore => $composableBuilder(
    column: $table.maxScore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get mpiXMm => $composableBuilder(
    column: $table.mpiXMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get mpiYMm => $composableBuilder(
    column: $table.mpiYMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get extremeSpreadMm => $composableBuilder(
    column: $table.extremeSpreadMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get verifiedAt => $composableBuilder(
    column: $table.verifiedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$SessionsTableOrderingComposer get sessionId {
    final $$SessionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionsTableOrderingComposer(
            $db: $db,
            $table: $db.sessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ShootersTableOrderingComposer get shooterId {
    final $$ShootersTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.shooterId,
      referencedTable: $db.shooters,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ShootersTableOrderingComposer(
            $db: $db,
            $table: $db.shooters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RoundsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RoundsTable> {
  $$RoundsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get roundNumber => $composableBuilder(
    column: $table.roundNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get declaredShots => $composableBuilder(
    column: $table.declaredShots,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get seriesNumber => $composableBuilder(
    column: $table.seriesNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get targetSheetNumber => $composableBuilder(
    column: $table.targetSheetNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get targetSlotIndex => $composableBuilder(
    column: $table.targetSlotIndex,
    builder: (column) => column,
  );

  GeneratedColumn<String> get targetSlotName => $composableBuilder(
    column: $table.targetSlotName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get scoringMode => $composableBuilder(
    column: $table.scoringMode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get baselineImagePath => $composableBuilder(
    column: $table.baselineImagePath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get afterImagePath => $composableBuilder(
    column: $table.afterImagePath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get rectifiedImagePath => $composableBuilder(
    column: $table.rectifiedImagePath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get markedImagePath => $composableBuilder(
    column: $table.markedImagePath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get cornersJson => $composableBuilder(
    column: $table.cornersJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalScore => $composableBuilder(
    column: $table.totalScore,
    builder: (column) => column,
  );

  GeneratedColumn<int> get maxScore =>
      $composableBuilder(column: $table.maxScore, builder: (column) => column);

  GeneratedColumn<double> get mpiXMm =>
      $composableBuilder(column: $table.mpiXMm, builder: (column) => column);

  GeneratedColumn<double> get mpiYMm =>
      $composableBuilder(column: $table.mpiYMm, builder: (column) => column);

  GeneratedColumn<double> get extremeSpreadMm => $composableBuilder(
    column: $table.extremeSpreadMm,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get verifiedAt => $composableBuilder(
    column: $table.verifiedAt,
    builder: (column) => column,
  );

  $$SessionsTableAnnotationComposer get sessionId {
    final $$SessionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionsTableAnnotationComposer(
            $db: $db,
            $table: $db.sessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ShootersTableAnnotationComposer get shooterId {
    final $$ShootersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.shooterId,
      referencedTable: $db.shooters,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ShootersTableAnnotationComposer(
            $db: $db,
            $table: $db.shooters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> holesRefs<T extends Object>(
    Expression<T> Function($$HolesTableAnnotationComposer a) f,
  ) {
    final $$HolesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.holes,
      getReferencedColumn: (t) => t.roundId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HolesTableAnnotationComposer(
            $db: $db,
            $table: $db.holes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RoundsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RoundsTable,
          RoundRow,
          $$RoundsTableFilterComposer,
          $$RoundsTableOrderingComposer,
          $$RoundsTableAnnotationComposer,
          $$RoundsTableCreateCompanionBuilder,
          $$RoundsTableUpdateCompanionBuilder,
          (RoundRow, $$RoundsTableReferences),
          RoundRow,
          PrefetchHooks Function({
            bool sessionId,
            bool shooterId,
            bool holesRefs,
          })
        > {
  $$RoundsTableTableManager(_$AppDatabase db, $RoundsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RoundsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RoundsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RoundsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> sessionId = const Value.absent(),
                Value<int?> shooterId = const Value.absent(),
                Value<int> roundNumber = const Value.absent(),
                Value<int> declaredShots = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> seriesNumber = const Value.absent(),
                Value<int> targetSheetNumber = const Value.absent(),
                Value<int> targetSlotIndex = const Value.absent(),
                Value<String?> targetSlotName = const Value.absent(),
                Value<String> scoringMode = const Value.absent(),
                Value<String?> baselineImagePath = const Value.absent(),
                Value<String?> afterImagePath = const Value.absent(),
                Value<String?> rectifiedImagePath = const Value.absent(),
                Value<String?> markedImagePath = const Value.absent(),
                Value<String?> cornersJson = const Value.absent(),
                Value<int?> totalScore = const Value.absent(),
                Value<int?> maxScore = const Value.absent(),
                Value<double?> mpiXMm = const Value.absent(),
                Value<double?> mpiYMm = const Value.absent(),
                Value<double?> extremeSpreadMm = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime?> verifiedAt = const Value.absent(),
              }) => RoundsCompanion(
                id: id,
                sessionId: sessionId,
                shooterId: shooterId,
                roundNumber: roundNumber,
                declaredShots: declaredShots,
                status: status,
                seriesNumber: seriesNumber,
                targetSheetNumber: targetSheetNumber,
                targetSlotIndex: targetSlotIndex,
                targetSlotName: targetSlotName,
                scoringMode: scoringMode,
                baselineImagePath: baselineImagePath,
                afterImagePath: afterImagePath,
                rectifiedImagePath: rectifiedImagePath,
                markedImagePath: markedImagePath,
                cornersJson: cornersJson,
                totalScore: totalScore,
                maxScore: maxScore,
                mpiXMm: mpiXMm,
                mpiYMm: mpiYMm,
                extremeSpreadMm: extremeSpreadMm,
                createdAt: createdAt,
                verifiedAt: verifiedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int sessionId,
                Value<int?> shooterId = const Value.absent(),
                required int roundNumber,
                required int declaredShots,
                Value<String> status = const Value.absent(),
                Value<int> seriesNumber = const Value.absent(),
                Value<int> targetSheetNumber = const Value.absent(),
                Value<int> targetSlotIndex = const Value.absent(),
                Value<String?> targetSlotName = const Value.absent(),
                Value<String> scoringMode = const Value.absent(),
                Value<String?> baselineImagePath = const Value.absent(),
                Value<String?> afterImagePath = const Value.absent(),
                Value<String?> rectifiedImagePath = const Value.absent(),
                Value<String?> markedImagePath = const Value.absent(),
                Value<String?> cornersJson = const Value.absent(),
                Value<int?> totalScore = const Value.absent(),
                Value<int?> maxScore = const Value.absent(),
                Value<double?> mpiXMm = const Value.absent(),
                Value<double?> mpiYMm = const Value.absent(),
                Value<double?> extremeSpreadMm = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime?> verifiedAt = const Value.absent(),
              }) => RoundsCompanion.insert(
                id: id,
                sessionId: sessionId,
                shooterId: shooterId,
                roundNumber: roundNumber,
                declaredShots: declaredShots,
                status: status,
                seriesNumber: seriesNumber,
                targetSheetNumber: targetSheetNumber,
                targetSlotIndex: targetSlotIndex,
                targetSlotName: targetSlotName,
                scoringMode: scoringMode,
                baselineImagePath: baselineImagePath,
                afterImagePath: afterImagePath,
                rectifiedImagePath: rectifiedImagePath,
                markedImagePath: markedImagePath,
                cornersJson: cornersJson,
                totalScore: totalScore,
                maxScore: maxScore,
                mpiXMm: mpiXMm,
                mpiYMm: mpiYMm,
                extremeSpreadMm: extremeSpreadMm,
                createdAt: createdAt,
                verifiedAt: verifiedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RoundsTable, RoundRow>(table),
                  $$RoundsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({sessionId = false, shooterId = false, holesRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [if (holesRefs) db.holes],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (sessionId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.sessionId,
                            referencedTable: $$RoundsTableReferences
                                ._sessionIdTable(db),
                            referencedColumn: $$RoundsTableReferences
                                ._sessionIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (shooterId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.shooterId,
                            referencedTable: $$RoundsTableReferences
                                ._shooterIdTable(db),
                            referencedColumn: $$RoundsTableReferences
                                ._shooterIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (holesRefs)
                        await $_getPrefetchedDataByColumns<
                          RoundRow,
                          $RoundsTable,
                          HoleRow,
                          $HolesTable
                        >(
                          currentTable: table,
                          referencedTable: $$RoundsTableReferences
                              ._holesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RoundsTableReferences(db, table, p0).holesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'round_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$RoundsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RoundsTable,
      RoundRow,
      $$RoundsTableFilterComposer,
      $$RoundsTableOrderingComposer,
      $$RoundsTableAnnotationComposer,
      $$RoundsTableCreateCompanionBuilder,
      $$RoundsTableUpdateCompanionBuilder,
      (RoundRow, $$RoundsTableReferences),
      RoundRow,
      PrefetchHooks Function({bool sessionId, bool shooterId, bool holesRefs})
    >;
typedef $$HolesTableCreateCompanionBuilder = HolesCompanion Function({
  Value<int> id,
  required int roundId,
  required String holeKey,
  required int orderIndex,
  required double xMm,
  required double yMm,
  Value<double> confidence,
  required String source,
  Value<String> flags,
  Value<double?> areaMm2,
  Value<int?> score,
});
typedef $$HolesTableUpdateCompanionBuilder = HolesCompanion Function({
  Value<int> id,
  Value<int> roundId,
  Value<String> holeKey,
  Value<int> orderIndex,
  Value<double> xMm,
  Value<double> yMm,
  Value<double> confidence,
  Value<String> source,
  Value<String> flags,
  Value<double?> areaMm2,
  Value<int?> score,
});

final class $$HolesTableReferences
    extends BaseReferences<_$AppDatabase, $HolesTable, HoleRow> {
  $$HolesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $RoundsTable _roundIdTable(_$AppDatabase db) =>
      db.rounds.createAlias('holes__round_id__rounds__id');

  $$RoundsTableProcessedTableManager get roundId {
    final $_column = $_itemColumn<int>('round_id')!;

    final manager = $$RoundsTableTableManager(
      $_db,
      $_db.rounds,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_roundIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$HolesTableFilterComposer extends Composer<_$AppDatabase, $HolesTable> {
  $$HolesTableFilterComposer({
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

  ColumnFilters<String> get holeKey => $composableBuilder(
    column: $table.holeKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get xMm => $composableBuilder(
    column: $table.xMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get yMm => $composableBuilder(
    column: $table.yMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get flags => $composableBuilder(
    column: $table.flags,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get areaMm2 => $composableBuilder(
    column: $table.areaMm2,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get score => $composableBuilder(
    column: $table.score,
    builder: (column) => ColumnFilters(column),
  );

  $$RoundsTableFilterComposer get roundId {
    final $$RoundsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.roundId,
      referencedTable: $db.rounds,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoundsTableFilterComposer(
            $db: $db,
            $table: $db.rounds,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HolesTableOrderingComposer
    extends Composer<_$AppDatabase, $HolesTable> {
  $$HolesTableOrderingComposer({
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

  ColumnOrderings<String> get holeKey => $composableBuilder(
    column: $table.holeKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get xMm => $composableBuilder(
    column: $table.xMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get yMm => $composableBuilder(
    column: $table.yMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get flags => $composableBuilder(
    column: $table.flags,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get areaMm2 => $composableBuilder(
    column: $table.areaMm2,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get score => $composableBuilder(
    column: $table.score,
    builder: (column) => ColumnOrderings(column),
  );

  $$RoundsTableOrderingComposer get roundId {
    final $$RoundsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.roundId,
      referencedTable: $db.rounds,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoundsTableOrderingComposer(
            $db: $db,
            $table: $db.rounds,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HolesTableAnnotationComposer
    extends Composer<_$AppDatabase, $HolesTable> {
  $$HolesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get holeKey =>
      $composableBuilder(column: $table.holeKey, builder: (column) => column);

  GeneratedColumn<int> get orderIndex => $composableBuilder(
    column: $table.orderIndex,
    builder: (column) => column,
  );

  GeneratedColumn<double> get xMm =>
      $composableBuilder(column: $table.xMm, builder: (column) => column);

  GeneratedColumn<double> get yMm =>
      $composableBuilder(column: $table.yMm, builder: (column) => column);

  GeneratedColumn<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => column,
  );

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get flags =>
      $composableBuilder(column: $table.flags, builder: (column) => column);

  GeneratedColumn<double> get areaMm2 =>
      $composableBuilder(column: $table.areaMm2, builder: (column) => column);

  GeneratedColumn<int> get score =>
      $composableBuilder(column: $table.score, builder: (column) => column);

  $$RoundsTableAnnotationComposer get roundId {
    final $$RoundsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.roundId,
      referencedTable: $db.rounds,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoundsTableAnnotationComposer(
            $db: $db,
            $table: $db.rounds,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HolesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HolesTable,
          HoleRow,
          $$HolesTableFilterComposer,
          $$HolesTableOrderingComposer,
          $$HolesTableAnnotationComposer,
          $$HolesTableCreateCompanionBuilder,
          $$HolesTableUpdateCompanionBuilder,
          (HoleRow, $$HolesTableReferences),
          HoleRow,
          PrefetchHooks Function({bool roundId})
        > {
  $$HolesTableTableManager(_$AppDatabase db, $HolesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HolesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HolesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HolesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> roundId = const Value.absent(),
                Value<String> holeKey = const Value.absent(),
                Value<int> orderIndex = const Value.absent(),
                Value<double> xMm = const Value.absent(),
                Value<double> yMm = const Value.absent(),
                Value<double> confidence = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String> flags = const Value.absent(),
                Value<double?> areaMm2 = const Value.absent(),
                Value<int?> score = const Value.absent(),
              }) => HolesCompanion(
                id: id,
                roundId: roundId,
                holeKey: holeKey,
                orderIndex: orderIndex,
                xMm: xMm,
                yMm: yMm,
                confidence: confidence,
                source: source,
                flags: flags,
                areaMm2: areaMm2,
                score: score,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int roundId,
                required String holeKey,
                required int orderIndex,
                required double xMm,
                required double yMm,
                Value<double> confidence = const Value.absent(),
                required String source,
                Value<String> flags = const Value.absent(),
                Value<double?> areaMm2 = const Value.absent(),
                Value<int?> score = const Value.absent(),
              }) => HolesCompanion.insert(
                id: id,
                roundId: roundId,
                holeKey: holeKey,
                orderIndex: orderIndex,
                xMm: xMm,
                yMm: yMm,
                confidence: confidence,
                source: source,
                flags: flags,
                areaMm2: areaMm2,
                score: score,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$HolesTable, HoleRow>(table),
                  $$HolesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({roundId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (roundId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.roundId,
                        referencedTable: $$HolesTableReferences._roundIdTable(
                          db,
                        ),
                        referencedColumn: $$HolesTableReferences
                            ._roundIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$HolesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HolesTable,
      HoleRow,
      $$HolesTableFilterComposer,
      $$HolesTableOrderingComposer,
      $$HolesTableAnnotationComposer,
      $$HolesTableCreateCompanionBuilder,
      $$HolesTableUpdateCompanionBuilder,
      (HoleRow, $$HolesTableReferences),
      HoleRow,
      PrefetchHooks Function({bool roundId})
    >;
typedef $$CustomTemplatesTableCreateCompanionBuilder =
    CustomTemplatesCompanion Function({
      required String id,
      required String json,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });
typedef $$CustomTemplatesTableUpdateCompanionBuilder =
    CustomTemplatesCompanion Function({
      Value<String> id,
      Value<String> json,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$CustomTemplatesTableFilterComposer
    extends Composer<_$AppDatabase, $CustomTemplatesTable> {
  $$CustomTemplatesTableFilterComposer({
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

  ColumnFilters<String> get json => $composableBuilder(
    column: $table.json,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CustomTemplatesTableOrderingComposer
    extends Composer<_$AppDatabase, $CustomTemplatesTable> {
  $$CustomTemplatesTableOrderingComposer({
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

  ColumnOrderings<String> get json => $composableBuilder(
    column: $table.json,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CustomTemplatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CustomTemplatesTable> {
  $$CustomTemplatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get json =>
      $composableBuilder(column: $table.json, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$CustomTemplatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CustomTemplatesTable,
          CustomTemplateRow,
          $$CustomTemplatesTableFilterComposer,
          $$CustomTemplatesTableOrderingComposer,
          $$CustomTemplatesTableAnnotationComposer,
          $$CustomTemplatesTableCreateCompanionBuilder,
          $$CustomTemplatesTableUpdateCompanionBuilder,
          (
            CustomTemplateRow,
            BaseReferences<
              _$AppDatabase,
              $CustomTemplatesTable,
              CustomTemplateRow
            >,
          ),
          CustomTemplateRow,
          PrefetchHooks Function()
        > {
  $$CustomTemplatesTableTableManager(
    _$AppDatabase db,
    $CustomTemplatesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CustomTemplatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CustomTemplatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CustomTemplatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> json = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CustomTemplatesCompanion(
                id: id,
                json: json,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String json,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CustomTemplatesCompanion.insert(
                id: id,
                json: json,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CustomTemplatesTable, CustomTemplateRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CustomTemplatesTable,
                    CustomTemplateRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CustomTemplatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CustomTemplatesTable,
      CustomTemplateRow,
      $$CustomTemplatesTableFilterComposer,
      $$CustomTemplatesTableOrderingComposer,
      $$CustomTemplatesTableAnnotationComposer,
      $$CustomTemplatesTableCreateCompanionBuilder,
      $$CustomTemplatesTableUpdateCompanionBuilder,
      (
        CustomTemplateRow,
        BaseReferences<_$AppDatabase, $CustomTemplatesTable, CustomTemplateRow>,
      ),
      CustomTemplateRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ShootersTableTableManager get shooters =>
      $$ShootersTableTableManager(_db, _db.shooters);
  $$SessionsTableTableManager get sessions =>
      $$SessionsTableTableManager(_db, _db.sessions);
  $$RoundsTableTableManager get rounds =>
      $$RoundsTableTableManager(_db, _db.rounds);
  $$HolesTableTableManager get holes =>
      $$HolesTableTableManager(_db, _db.holes);
  $$CustomTemplatesTableTableManager get customTemplates =>
      $$CustomTemplatesTableTableManager(_db, _db.customTemplates);
}
