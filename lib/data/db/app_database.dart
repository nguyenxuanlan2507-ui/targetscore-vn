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
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        beforeOpen: (details) async {
          // Bắt buộc bật khoá ngoại để ON DELETE CASCADE hoạt động.
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
