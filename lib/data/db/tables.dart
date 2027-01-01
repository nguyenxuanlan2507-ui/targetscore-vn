import 'package:drift/drift.dart';

@DataClassName('ShooterRow')
class Shooters extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get code => text().withLength(min: 1, max: 50).unique()();
  TextColumn get fullName => text().withLength(min: 1, max: 200)();
  TextColumn get rank => text().nullable()();
  TextColumn get unit => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@DataClassName('SessionRow')
class Sessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 200)();
  RealColumn get distanceM => real()();
  TextColumn get templateId => text()();
  TextColumn get templateJson => text()();
  TextColumn get caliberName => text()();
  RealColumn get caliberMm => real()();
  IntColumn get shotsPerRound => integer()();
  TextColumn get scoringRule => text()();
  TextColumn get weatherNote => text().nullable()();
  TextColumn get clickUnit => text().nullable()();
  RealColumn get clickValue => real().nullable()();
  // Schema v2: loại súng, bài bắn và danh sách bia của buổi bắn.
  TextColumn get weaponCode => text().nullable()();
  TextColumn get courseCode => text().nullable()();
  TextColumn get courseSlotsJson => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@DataClassName('RoundRow')
class Rounds extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId =>
      integer().references(Sessions, #id, onDelete: KeyAction.cascade)();
  IntColumn get shooterId => integer()
      .nullable()
      .references(Shooters, #id, onDelete: KeyAction.setNull)();
  IntColumn get roundNumber => integer()();
  IntColumn get declaredShots => integer()();
  TextColumn get status => text().withDefault(const Constant('DRAFT'))();
  // Schema v2: theo dõi 10 loạt / 1 tấm bia giấy & nhiều bia trong 1 loạt.
  IntColumn get seriesNumber => integer().withDefault(const Constant(1))();
  IntColumn get targetSheetNumber => integer().withDefault(const Constant(1))();
  IntColumn get targetSlotIndex => integer().withDefault(const Constant(0))();
  TextColumn get targetSlotName => text().nullable()();
  TextColumn get scoringMode =>
      text().withDefault(const Constant('RING_5_10'))();

  TextColumn get baselineImagePath => text().nullable()();
  TextColumn get afterImagePath => text().nullable()();
  TextColumn get rectifiedImagePath => text().nullable()();
  TextColumn get markedImagePath => text().nullable()();
  TextColumn get cornersJson => text().nullable()();
  IntColumn get totalScore => integer().nullable()();
  IntColumn get maxScore => integer().nullable()();
  RealColumn get mpiXMm => real().nullable()();
  RealColumn get mpiYMm => real().nullable()();
  RealColumn get extremeSpreadMm => real().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get verifiedAt => dateTime().nullable()();
}

@DataClassName('HoleRow')
class Holes extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get roundId =>
      integer().references(Rounds, #id, onDelete: KeyAction.cascade)();
  TextColumn get holeKey => text()();
  IntColumn get orderIndex => integer()();
  RealColumn get xMm => real()();
  RealColumn get yMm => real()();
  RealColumn get confidence => real().withDefault(const Constant(1.0))();
  TextColumn get source => text()();
  TextColumn get flags => text().withDefault(const Constant(''))();
  RealColumn get areaMm2 => real().nullable()();
  IntColumn get score => integer().nullable()();
}

@DataClassName('CustomTemplateRow')
class CustomTemplates extends Table {
  TextColumn get id => text()();
  TextColumn get json => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
