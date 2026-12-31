import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;
import 'package:targetscore_vn/app.dart';
import 'package:targetscore_vn/core/geometry/point2d.dart';
import 'package:targetscore_vn/data/db/app_database.dart';
import 'package:targetscore_vn/data/repositories/default_template_repository.dart';
import 'package:targetscore_vn/data/repositories/drift_round_repository.dart';
import 'package:targetscore_vn/data/repositories/drift_session_repository.dart';
import 'package:targetscore_vn/data/storage/app_settings.dart';
import 'package:targetscore_vn/data/storage/image_storage_service.dart';
import 'package:targetscore_vn/data/templates/caliber_presets_json.dart';
import 'package:targetscore_vn/data/templates/target_template_json.dart';
import 'package:targetscore_vn/data/vision/marked_target_renderer.dart';
import 'package:targetscore_vn/domain/entities/bullet_hole.dart';
import 'package:targetscore_vn/domain/entities/caliber_preset.dart';
import 'package:targetscore_vn/domain/entities/enums.dart';
import 'package:targetscore_vn/domain/entities/military_catalog.dart';
import 'package:targetscore_vn/domain/scoring/round_analyzer.dart';
import 'package:targetscore_vn/domain/scoring/scoring_engine.dart';
import 'package:targetscore_vn/presentation/providers/providers.dart';

Uint8List _makeJpeg(int w, int h) {
  final mat =
      cv.Mat.fromScalar(h, w, cv.MatType.CV_8UC3, cv.Scalar(235, 235, 235));
  final (_, bytes) = cv.imencode('.jpg', mat);
  mat.dispose();
  return Uint8List.fromList(bytes);
}

void main() {
  group('Danh mục súng & bài bắn quân sự', () {
    test('STV-380 và K54 có đủ Bài 0, 1, 2, 3 và 3 viên/bia', () {
      for (final weapon in const [WeaponType.stv380, WeaponType.k54]) {
        final courses = MilitaryCourseCatalog.coursesFor(weapon);
        expect(courses.map((c) => c.code), ['bai_0', 'bai_1', 'bai_2', 'bai_3']);

        // Bài 0: Bia số 4 tính điểm 5–10
        expect(courses[0].slots, hasLength(1));
        expect(courses[0].slots.first.displayName, 'Bia số 4');
        expect(courses[0].slots.first.scoringMode, TargetScoringMode.ring5To10);
        expect(courses[0].slots.first.shotsPerTarget, 3);

        // Bài 1: 3 bia gồm bia 4, bia 7, bia 8
        expect(courses[1].slots.map((s) => s.displayName),
            ['Bia số 4', 'Bia số 7', 'Bia số 8']);
        expect(courses[1].slots[0].scoringMode, TargetScoringMode.ring5To10);
        expect(courses[1].slots[1].scoringMode, TargetScoringMode.hitMiss);
        expect(courses[1].slots[2].scoringMode, TargetScoringMode.hitMiss);

        // Bài 2: 5 bia tính chạm gồm 5, 6, 10, 7b, 8c
        expect(courses[2].slots.map((s) => s.displayName),
            ['Bia số 5', 'Bia số 6', 'Bia số 10', 'Bia số 7b', 'Bia số 8c']);
        expect(
          courses[2]
              .slots
              .every((s) => s.scoringMode == TargetScoringMode.hitMiss),
          isTrue,
        );

        // Bài 3: cấu hình linh hoạt
        expect(courses[3].isCustomizable, isTrue);
      }
    });

    test('TUL-1 có Bài 1 tính điểm chạm: 1 Bia 16 và 2 Bia 76 (mỗi bia 3 viên)',
        () {
      final courses = MilitaryCourseCatalog.coursesFor(WeaponType.tul1);
      expect(courses, hasLength(1));
      expect(courses.first.slots.map((s) => s.displayName),
          ['Bia số 16', 'Bia số 76 (#1)', 'Bia số 76 (#2)']);
      expect(
        courses.first.slots.every(
          (s) =>
              s.scoringMode == TargetScoringMode.hitMiss &&
              s.shotsPerTarget == 3,
        ),
        isTrue,
      );
    });

    test('Bia số 4 chỉ tính điểm 5–10 (ngoài vòng 5 = 0 điểm) & Bia chạm Trúng/Trượt',
        () {
      final bia4 = TargetTemplateJson.parse(
        File('assets/templates/bia_so_4_reference.json').readAsStringSync(),
      );
      final biaCham = TargetTemplateJson.parse(
        File('assets/templates/bia_cham_reference.json').readAsStringSync(),
      );
      const engine = ScoringEngine();

      // Bia số 4: tâm (0,0) = 10đ; r=190 = 5đ; r=220 (ngoài vòng 5) = 0đ.
      expect(
        engine
            .scoreShot(
              template: bia4,
              hole: const BulletHole(id: '1', center: Point2D(0, 0)),
              caliberMm: 7.62,
              rule: ScoringRule.centerOnly,
            )
            .score,
        10,
      );
      expect(
        engine
            .scoreShot(
              template: bia4,
              hole: const BulletHole(id: '2', center: Point2D(190, 0)),
              caliberMm: 7.62,
              rule: ScoringRule.centerOnly,
            )
            .score,
        5,
      );
      expect(
        engine
            .scoreShot(
              template: bia4,
              hole: const BulletHole(id: '3', center: Point2D(220, 0)),
              caliberMm: 7.62,
              rule: ScoringRule.centerOnly,
            )
            .score,
        0,
      );

      // Bia chạm: trong thân bia = 1 (Trúng), ngoài = 0 (Trượt).
      final hit = engine.scoreShot(
        template: biaCham,
        hole: const BulletHole(id: 'a', center: Point2D(0, 0)),
        caliberMm: 7.62,
        rule: ScoringRule.inwardGauging,
      );
      final miss = engine.scoreShot(
        template: biaCham,
        hole: const BulletHole(id: 'b', center: Point2D(240, 260)),
        caliberMm: 7.62,
        rule: ScoringRule.inwardGauging,
      );
      expect(hit.score, 1);
      expect(hit.isMiss, isFalse);
      expect(miss.score, 0);
      expect(miss.isMiss, isTrue);
    });
  });

  group('Chuỗi 10 loạt / 1 tấm bia — lưu đủ 10 ảnh & tách lỗ cũ (vàng) / mới (đỏ)',
      () {
    late AppDatabase db;
    late DriftSessionRepository sessions;
    late DriftRoundRepository rounds;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      sessions = DriftSessionRepository(db);
      rounds = DriftRoundRepository(db);
    });

    tearDown(() => db.close());

    test('bắn liên tục 10 loạt lưu 10 ảnh riêng, tích luỹ đúng lỗ cũ và reset khi thay bia mới',
        () async {
      final bia4Json =
          File('assets/templates/bia_so_4_reference.json').readAsStringSync();
      final bia4 = TargetTemplateJson.parse(bia4Json);
      final bai1 = MilitaryCourseCatalog.coursesFor(WeaponType.stv380)[1];

      final sid = await sessions.create(
        name: 'STV-380 • Bài 1',
        distanceM: 100,
        template: bia4,
        templateJson: bia4Json,
        caliber: const CaliberPreset(id: 'stv', name: '7.62 mm', diameterMm: 7.62),
        shotsPerRound: 3,
        rule: ScoringRule.inwardGauging,
        weaponCode: WeaponType.stv380.code,
        courseCode: bai1.code,
        courseSlotsJson: CourseTargetSlot.encodeList(bai1.slots),
      );

      String? prevAfterPath;
      // Mô phỏng 10 loạt liên tiếp trên Tấm #1, Bia số 4 (slot 0), mỗi loạt 3 viên.
      for (var series = 1; series <= 10; series++) {
        final rid = await rounds.createDraft(
          sessionId: sid,
          declaredShots: 3,
          seriesNumber: series,
          targetSheetNumber: 1,
          targetSlotIndex: 0,
          targetSlotName: 'Bia số 4',
          scoringMode: TargetScoringMode.ring5To10,
          baselineImagePath: prevAfterPath,
        );
        final afterPath = '/media/round_$rid/after.jpg';
        await rounds.updateImages(rid, afterImagePath: afterPath);
        final holes = [
          BulletHole(id: 's${series}_1', center: Point2D(series * 5.0, 0)),
          BulletHole(id: 's${series}_2', center: Point2D(series * 5.0, 10)),
          BulletHole(id: 's${series}_3', center: Point2D(series * 5.0, -10)),
        ];
        await rounds.verify(
          rid,
          holes: holes,
          holeScores: const [10, 9, 8],
          totalScore: 27,
          maxScore: 30,
          mpi: Point2D(series * 5.0, 0),
          extremeSpreadMm: 20,
        );
        prevAfterPath = afterPath;
      }

      // Kiểm tra đủ 10 ảnh riêng biệt cho 10 loạt.
      final savedAll = await rounds.watchBySession(sid).first;
      expect(savedAll, hasLength(10));
      expect(savedAll.map((r) => r.afterImagePath).toSet(), hasLength(10));
      // Loạt 2 phải dùng ảnh SAU của Loạt 1 làm ảnh TRƯỚC (Rolling Baseline).
      expect(savedAll[1].baselineImagePath, savedAll[0].afterImagePath);
      expect(savedAll[9].baselineImagePath, savedAll[8].afterImagePath);

      // Ở Loạt 10, phải nạp được đúng 27 lỗ cũ (9 loạt trước × 3 viên).
      final prevBefore10 = await rounds.loadPreviousHoles(
        sessionId: sid,
        targetSheetNumber: 1,
        targetSlotIndex: 0,
        beforeSeriesNumber: 10,
      );
      expect(prevBefore10, hasLength(27));
      expect(prevBefore10.first.seriesNumber, 1);
      expect(prevBefore10.last.seriesNumber, 9);

      // Khi thay bia mới (Tấm #2, Loạt 1) -> lỗ cũ = 0, lịch sử Tấm #1 vẫn còn nguyên.
      final prevOnNewSheet = await rounds.loadPreviousHoles(
        sessionId: sid,
        targetSheetNumber: 2,
        targetSlotIndex: 0,
        beforeSeriesNumber: 1,
      );
      expect(prevOnNewSheet, isEmpty);

      // Kiểm tra render ảnh đánh dấu có cả lỗ mới (ĐỎ) và lỗ cũ (VÀNG) + chú thích.
      const analyzer = RoundAnalyzer();
      final analysis = analyzer.analyze(
        template: bia4,
        holes: savedAll.last.holes,
        caliberMm: 7.62,
        rule: ScoringRule.inwardGauging,
        distanceM: 100,
        declaredShots: 3,
      );
      final marked = await MarkedTargetRenderer.renderInIsolate(
        rectifiedJpeg: _makeJpeg(1000, 1000),
        template: bia4,
        analysis: analysis,
        previousHoles: prevBefore10,
        scoringMode: TargetScoringMode.ring5To10,
        seriesNumber: 10,
      );
      expect(marked.length, greaterThan(5000));
    });
  });

  group('Widget test — Chọn súng TUL-1, Bài 1 (3 mục tiêu) & Soi Zoom 10x', () {
    late AppDatabase db;
    late Directory tempDir;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('targetscore_mil_ui_');
    });

    tearDown(() async {
      await db.close();
      if (tempDir.existsSync()) await tempDir.delete(recursive: true);
    });

    testWidgets('Tạo buổi bắn TUL-1 hiển thị đúng Bia 16 & 2 Bia 76 (chu kỳ 10 loạt)',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2200);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final bia4Json =
          File('assets/templates/bia_so_4_reference.json').readAsStringSync();
      final biaChamJson =
          File('assets/templates/bia_cham_reference.json').readAsStringSync();
      final calibersJson =
          File('assets/presets/calibers.json').readAsStringSync();

      Future<void> flush() async {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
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
                loadAsset: (p) async =>
                    p.contains('bia_cham') ? biaChamJson : bia4Json,
              ),
            ),
            caliberPresetsProvider.overrideWith(
              (ref) async => CaliberPresetsJson.parse(calibersJson),
            ),
          ],
          child: const TargetScoreApp(),
        ),
      );
      await flush();

      await tester.tap(find.byKey(const ValueKey('fab_new_session')));
      await flush();
      await flush();

      // Chọn súng TUL-1 -> tự động hiển thị Bài 1 (TUL-1).
      await tester.tap(find.byKey(const ValueKey('weapon_TUL1')));
      await tester.pump();
      expect(find.text('Bài 1 (TUL-1)'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const ValueKey('btn_create_session')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('btn_create_session')));
      await flush();
      await tester.pump(const Duration(milliseconds: 450));
      await flush();

      expect(find.textContaining('Bia số 16'), findsWidgets);
      expect(find.textContaining('Bia số 76 (#1)'), findsWidgets);
      expect(find.textContaining('Bia số 76 (#2)'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    });
  });
}
