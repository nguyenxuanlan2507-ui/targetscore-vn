import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:targetscore_vn/app.dart';
import 'package:targetscore_vn/core/geometry/point2d.dart';
import 'package:targetscore_vn/data/db/app_database.dart';
import 'package:targetscore_vn/data/repositories/default_template_repository.dart';
import 'package:targetscore_vn/data/storage/app_settings.dart';
import 'package:targetscore_vn/data/storage/image_storage_service.dart';
import 'package:targetscore_vn/data/templates/caliber_presets_json.dart';
import 'package:targetscore_vn/data/templates/target_template_json.dart';
import 'package:targetscore_vn/domain/entities/bullet_hole.dart';
import 'package:targetscore_vn/domain/entities/caliber_preset.dart';
import 'package:targetscore_vn/domain/entities/enums.dart';
import 'package:targetscore_vn/presentation/controllers/hitl_editor_controller.dart';
import 'package:targetscore_vn/presentation/providers/providers.dart';

void main() {
  group('HitlEditorController — thêm, kéo, xoá, tách lỗ chồng thời gian thực',
      () {
    final template = TargetTemplateJson.parse(
      File('assets/templates/concentric_default.json').readAsStringSync(),
    );

    HitlEditorController buildCtrl(List<BulletHole> holes) =>
        HitlEditorController(
          template: template,
          caliberMm: 5.56,
          rule: ScoringRule.inwardGauging,
          distanceM: 100,
          declaredShots: 3,
          initialHoles: holes,
        );

    test('thêm lỗ mới cập nhật tổng điểm và nguồn MANUAL', () {
      final c = buildCtrl(const []);
      expect(c.state.analysis.totalScore, 0);

      final added = c.addHole(const Point2D(0, 0));
      expect(added.source, HoleSource.manual);
      expect(c.state.holes, hasLength(1));
      expect(c.state.analysis.totalScore, 10);
      expect(c.state.analysis.innerTenCount, 1);
      expect(c.state.dirty, isTrue);
    });

    test('kéo di chuyển tâm lỗ tính lại điểm và MPI tức thì', () {
      final c = buildCtrl(const [
        BulletHole(id: 'a', center: Point2D(25, 0)), // vòng 8
      ]);
      expect(c.state.analysis.totalScore, 8);

      c.moveHole('a', const Point2D(2, 0)); // kéo vào vòng 10
      expect(c.state.analysis.totalScore, 10);
      expect(c.state.holes.first.source, HoleSource.manual);
      expect(c.state.analysis.group!.mpi.x, closeTo(2, 1e-9));

      c.nudgeSelected(0.5, -1.0);
      expect(c.state.holes.first.center, const Point2D(2.5, -1.0));
    });

    test('tách vùng SUSPECTED_OVERLAP thành 2 lỗ và gỡ cờ overlap', () {
      final c = buildCtrl(const [
        BulletHole(
          id: 'ov1',
          center: Point2D(0, 0),
          confidence: 0.5,
          flags: {HoleFlag.suspectedOverlap},
        ),
      ]);
      expect(c.state.holes, hasLength(1));
      expect(c.state.holes.first.isSuspectedOverlap, isTrue);

      c.splitHoleIntoTwo('ov1');
      expect(c.state.holes, hasLength(2));
      expect(c.state.holes.every((h) => !h.isSuspectedOverlap), isTrue);
      expect(c.state.holes.every((h) => h.source == HoleSource.manual), isTrue);
      expect(c.state.analysis.totalScore, 20);
      expect(c.state.analysis.group!.extremeSpreadMm, greaterThan(3.0));
    });

    test('xoá lỗ nhầm cập nhật số lượng và tổng điểm', () {
      final c = buildCtrl(const [
        BulletHole(id: 'a', center: Point2D(0, 0)),
        BulletHole(id: 'b', center: Point2D(35, 0)),
      ]);
      expect(c.state.analysis.totalScore, 17);

      c.deleteHole('b');
      expect(c.state.holes, hasLength(1));
      expect(c.state.analysis.totalScore, 10);
    });
  });

  group('Widget tests — luồng tạo buổi bắn, xạ thủ và chốt điểm VERIFIED', () {
    late AppDatabase db;
    late Directory tempDir;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('targetscore_ui_');
    });

    tearDown(() async {
      await db.close();
      if (tempDir.existsSync()) await tempDir.delete(recursive: true);
    });

    final bia4Json =
        File('assets/templates/bia_so_4_reference.json').readAsStringSync();
    final biaChamJson =
        File('assets/templates/bia_cham_reference.json').readAsStringSync();
    final concentricJson =
        File('assets/templates/concentric_default.json').readAsStringSync();
    final polygonJson =
        File('assets/templates/polygon_reference.json').readAsStringSync();
    final calibersJson =
        File('assets/presets/calibers.json').readAsStringSync();

    List<dynamic> buildOverrides() => [
          appDatabaseProvider.overrideWithValue(db),
          imageStorageProvider.overrideWithValue(
            ImageStorageService(rootDirectoryProvider: () async => tempDir),
          ),
          appSettingsStorageProvider.overrideWithValue(
            AppSettingsStorage(rootDirectoryProvider: () async => tempDir),
          ),
          templateRepositoryProvider.overrideWithValue(
            DefaultTemplateRepository(
              database: db,
              loadAsset: (p) async {
                if (p.contains('bia_so_4')) return bia4Json;
                if (p.contains('bia_cham')) return biaChamJson;
                if (p.contains('polygon')) return polygonJson;
                return concentricJson;
              },
            ),
          ),
          caliberPresetsProvider.overrideWith(
            (ref) async => CaliberPresetsJson.parse(calibersJson),
          ),
        ];

    Future<void> flush(WidgetTester tester) async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    testWidgets('Trang chủ hiển thị trạng thái rỗng và mở màn tạo buổi bắn',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2200);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: buildOverrides().cast(),
          child: const TargetScoreApp(),
        ),
      );
      await flush(tester);

      expect(find.text('TargetScore VN'), findsOneWidget);
      expect(find.textContaining('Chưa có buổi bắn'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('fab_new_session')));
      await flush(tester);
      await flush(tester);

      expect(find.byKey(const ValueKey('input_session_name')), findsOneWidget);
      await tester.enterText(
          find.byKey(const ValueKey('input_session_name')), 'Buổi bắn 200m');
      await tester.ensureVisible(find.byKey(const ValueKey('btn_create_session')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('btn_create_session')));
      await flush(tester);
      await tester.pump(const Duration(milliseconds: 450));
      await flush(tester);

      expect(find.text('Buổi bắn 200m'), findsWidgets);
      expect(find.byKey(const ValueKey('fab_new_round')), findsOneWidget);

      // Unmount cây widget & xả Timer(Duration.zero) của Drift StreamQueryStore.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    });

    testWidgets('ResultReviewScreen cho tách lỗ chồng và chốt điểm VERIFIED',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2200);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final template = TargetTemplateJson.parse(concentricJson);

      final container = ProviderContainer(overrides: buildOverrides().cast());
      addTearDown(container.dispose);

      late int roundId;
      await tester.runAsync(() async {
        final sessionId =
            await container.read(sessionRepositoryProvider).create(
                  name: 'Bắn thử HITL',
                  distanceM: 100,
                  template: template,
                  templateJson: concentricJson,
                  caliber: const CaliberPreset(
                      id: '5_56', name: '5.56 mm', diameterMm: 5.56),
                  shotsPerRound: 2,
                  rule: ScoringRule.inwardGauging,
                );
        roundId = await container.read(roundRepositoryProvider).createDraft(
              sessionId: sessionId,
              declaredShots: 2,
            );
        await container.read(roundRepositoryProvider).saveDraftHoles(
          roundId,
          const [
            BulletHole(
              id: 'ov_1',
              center: Point2D(0, 0),
              confidence: 0.45,
              flags: {HoleFlag.suspectedOverlap},
            ),
          ],
        );
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: TargetScoreAppTestHost(roundId: roundId),
        ),
      );
      await flush(tester);
      await flush(tester);

      // Hiển thị cảnh báo nghi chồng lỗ và thiếu 1 lỗ.
      expect(find.textContaining('nghi vấn chồng lỗ'), findsOneWidget);

      // Chạm chip viên #1 để chọn, sau đó bấm "Tách làm 2 lỗ".
      final shotChip = find.textContaining('#1:');
      await tester.ensureVisible(shotChip);
      await tester.pump();
      await tester.tap(shotChip);
      await tester.pump();
      await tester.ensureVisible(find.byKey(const ValueKey('btn_split_hole')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('btn_split_hole')));
      await tester.pump();

      expect(find.textContaining('20/20 điểm'), findsOneWidget);

      // Bấm "Chốt & Lưu Bảng Điểm" → lưu trạng thái VERIFIED vào SQLite.
      await tester.tap(find.byKey(const ValueKey('btn_verify_round')));
      await flush(tester);
      await flush(tester);

      final saved = await tester.runAsync(
        () => container.read(roundRepositoryProvider).getById(roundId),
      );
      expect(saved, isNotNull);
      expect(saved!.status, RoundStatus.verified);
      expect(saved.totalScore, 20);
      expect(saved.holes, hasLength(2));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    });
  });
}

/// Host đơn giản gắn `ResultReviewScreen` vào GoRouter để test nút chốt điểm.
class TargetScoreAppTestHost extends ConsumerWidget {
  const TargetScoreAppTestHost({super.key, required this.roundId});

  final int roundId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (router.state.uri.path == '/') {
        router.go('/round/$roundId/review');
      }
    });
    return const TargetScoreApp();
  }
}
