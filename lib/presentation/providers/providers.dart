import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/app_database.dart';
import '../../data/export/report_export_service.dart';
import '../../data/export/word_export_service.dart';
import '../../data/repositories/default_template_repository.dart';
import '../../data/repositories/drift_round_repository.dart';
import '../../data/repositories/drift_session_repository.dart';
import '../../data/repositories/drift_shooter_repository.dart';
import '../../data/storage/app_settings.dart';
import '../../data/storage/image_storage_service.dart';
import '../../data/templates/caliber_presets_json.dart';
import '../../domain/entities/caliber_preset.dart';
import '../../domain/entities/session_models.dart';
import '../../domain/entities/target_template.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/scoring/round_analyzer.dart';
import '../../domain/scoring/scoring_engine.dart';

/// Cơ sở dữ liệu SQLite cục bộ. Có thể override trong test bằng DB in-memory.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase(driftDatabase(name: 'targetscore_vn'));
  ref.onDispose(db.close);
  return db;
});

final shooterRepositoryProvider = Provider<ShooterRepository>(
  (ref) => DriftShooterRepository(ref.watch(appDatabaseProvider)),
);

final sessionRepositoryProvider = Provider<SessionRepository>(
  (ref) => DriftSessionRepository(ref.watch(appDatabaseProvider)),
);

final roundRepositoryProvider = Provider<RoundRepository>(
  (ref) => DriftRoundRepository(ref.watch(appDatabaseProvider)),
);

final templateRepositoryProvider = Provider<TemplateRepository>(
  (ref) => DefaultTemplateRepository(
    database: ref.watch(appDatabaseProvider),
    loadAsset: rootBundle.loadString,
  ),
);

final imageStorageProvider = Provider<ImageStorageService>(
  (ref) => ImageStorageService(),
);

final reportExportProvider = Provider<ReportExportService>(
  (ref) => ReportExportService(),
);

final wordExportProvider = Provider<WordExportService>(
  (ref) => WordExportService(),
);

final appSettingsStorageProvider = Provider<AppSettingsStorage>(
  (ref) => AppSettingsStorage(),
);

class AppSettingsNotifier extends AsyncNotifier<AppSettings> {
  @override
  Future<AppSettings> build() => ref.watch(appSettingsStorageProvider).load();

  Future<void> updateSettings(AppSettings next) async {
    state = AsyncData(next);
    await ref.read(appSettingsStorageProvider).save(next);
  }
}

final appSettingsProvider =
    AsyncNotifierProvider<AppSettingsNotifier, AppSettings>(
  AppSettingsNotifier.new,
);

/// Danh sách mẫu bia (dựng sẵn + tuỳ chỉnh).
final templatesProvider = FutureProvider<List<TargetTemplate>>(
  (ref) => ref.watch(templateRepositoryProvider).loadAll(),
);

/// Danh sách cỡ đạn có sẵn.
final caliberPresetsProvider = FutureProvider<List<CaliberPreset>>((ref) async {
  final source = await rootBundle.loadString('assets/presets/calibers.json');
  return CaliberPresetsJson.parse(source);
});

final shootersProvider = StreamProvider<List<Shooter>>(
  (ref) => ref.watch(shooterRepositoryProvider).watchAll(),
);

final sessionsProvider = StreamProvider<List<ShootingSession>>(
  (ref) => ref.watch(sessionRepositoryProvider).watchAll(),
);

final sessionRoundsProvider =
    StreamProvider.family<List<ShotRound>, int>((ref, sessionId) {
  return ref.watch(roundRepositoryProvider).watchBySession(sessionId);
});

final scoringEngineProvider = Provider<ScoringEngine>((ref) {
  final tol =
      ref.watch(appSettingsProvider).value?.boundaryToleranceMm ?? 0.5;
  return ScoringEngine(boundaryToleranceMm: tol);
});

final roundAnalyzerProvider = Provider<RoundAnalyzer>(
  (ref) => RoundAnalyzer(scoringEngine: ref.watch(scoringEngineProvider)),
);
