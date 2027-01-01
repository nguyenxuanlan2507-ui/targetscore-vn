import 'package:drift/drift.dart';

import 'tables.dart';

part 'app_database.g.dart';

/// Cơ sở dữ liệu SQLite cục bộ (hoạt động 100% offline).
@DriftDatabase(
  tables: [Shooters, Sessions, Rounds, Holes, CustomTemplates],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(sessions, sessions.weaponCode);
            await m.addColumn(sessions, sessions.courseCode);
            await m.addColumn(sessions, sessions.courseSlotsJson);
            await m.addColumn(rounds, rounds.seriesNumber);
            await m.addColumn(rounds, rounds.targetSheetNumber);
            await m.addColumn(rounds, rounds.targetSlotIndex);
            await m.addColumn(rounds, rounds.targetSlotName);
            await m.addColumn(rounds, rounds.scoringMode);
          }
          if (from < 3) {
            await m.addColumn(shooters, shooters.rank);
          }
        },
        beforeOpen: (details) async {
          // Bắt buộc bật khoá ngoại để ON DELETE CASCADE hoạt động.
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
