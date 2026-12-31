import 'package:drift/drift.dart';

import '../../domain/entities/caliber_preset.dart';
import '../../domain/entities/enums.dart';
import '../../domain/entities/session_models.dart';
import '../../domain/entities/target_template.dart';
import '../../domain/repositories/repositories.dart';
import '../db/app_database.dart';

class DriftSessionRepository implements SessionRepository {
  DriftSessionRepository(this._db);

  final AppDatabase _db;

  ShootingSession _map(SessionRow r) => ShootingSession(
        id: r.id,
        name: r.name,
        distanceM: r.distanceM,
        templateId: r.templateId,
        templateJson: r.templateJson,
        caliberName: r.caliberName,
        caliberMm: r.caliberMm,
        shotsPerRound: r.shotsPerRound,
        rule: ScoringRule.fromJsonValue(r.scoringRule),
        weatherNote: r.weatherNote,
        clickUnit:
            r.clickUnit == null ? null : ClickUnit.fromDbValue(r.clickUnit!),
        clickValue: r.clickValue,
        weaponCode: r.weaponCode,
        courseCode: r.courseCode,
        courseSlotsJson: r.courseSlotsJson,
        createdAt: r.createdAt,
      );

  @override
  Stream<List<ShootingSession>> watchAll() {
    final query = _db.select(_db.sessions)
      ..orderBy([
        (t) => OrderingTerm.desc(t.createdAt),
        (t) => OrderingTerm.desc(t.id),
      ]);
    return query.watch().map((rows) => rows.map(_map).toList());
  }

  @override
  Future<ShootingSession?> getById(int id) async {
    final row = await (_db.select(_db.sessions)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _map(row);
  }

  @override
  Future<int> create({
    required String name,
    required double distanceM,
    required TargetTemplate template,
    required String templateJson,
    required CaliberPreset caliber,
    required int shotsPerRound,
    required ScoringRule rule,
    String? weatherNote,
    ClickUnit? clickUnit,
    double? clickValue,
    String? weaponCode,
    String? courseCode,
    String? courseSlotsJson,
  }) {
    return _db.into(_db.sessions).insert(
          SessionsCompanion.insert(
            name: name.trim(),
            distanceM: distanceM,
            templateId: template.id,
            templateJson: templateJson,
            caliberName: caliber.name,
            caliberMm: caliber.diameterMm,
            shotsPerRound: shotsPerRound,
            scoringRule: rule.jsonValue,
            weatherNote: Value(weatherNote),
            clickUnit: Value(clickUnit?.dbValue),
            clickValue: Value(clickValue),
            weaponCode: Value(weaponCode),
            courseCode: Value(courseCode),
            courseSlotsJson: Value(courseSlotsJson),
          ),
        );
  }

  @override
  Future<void> delete(int id) async {
    await (_db.delete(_db.sessions)..where((t) => t.id.equals(id))).go();
  }
}
