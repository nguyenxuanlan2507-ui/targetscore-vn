import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;
import 'package:targetscore_vn/core/geometry/point2d.dart';
import 'package:targetscore_vn/data/export/report_export_service.dart';
import 'package:targetscore_vn/data/storage/app_settings.dart';
import 'package:targetscore_vn/data/storage/image_storage_service.dart';
import 'package:targetscore_vn/data/templates/target_template_json.dart';
import 'package:targetscore_vn/data/vision/marked_target_renderer.dart';
import 'package:targetscore_vn/data/vision/pipeline_models.dart';
import 'package:targetscore_vn/domain/ballistics/sight_adjustment.dart';
import 'package:targetscore_vn/domain/entities/bullet_hole.dart';
import 'package:targetscore_vn/domain/entities/enums.dart';
import 'package:targetscore_vn/domain/entities/session_models.dart';
import 'package:targetscore_vn/domain/scoring/round_analyzer.dart';

Uint8List makeBlankJpeg(int width, int height) {
  final mat = cv.Mat.fromScalar(
    height,
    width,
    cv.MatType.CV_8UC3,
    cv.Scalar(235, 235, 235),
  );
  final (_, bytes) = cv.imencode('.jpg', mat);
  mat.dispose();
  return Uint8List.fromList(bytes);
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('targetscore_test_');
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('ImageStorageService (lưu ảnh + tự nén preview + xoá)', () {
    test('lưu ảnh lớn 2400x1800 tự tạo preview <= 1280px và xoá sạch', () async {
      final storage = ImageStorageService(
        rootDirectoryProvider: () async => tempDir,
      );
      final raw = makeBlankJpeg(2400, 1800);
      final savedPath = await storage.saveImage(7, 'after.jpg', raw);

      expect(File(savedPath).existsSync(), isTrue);
      final previewPath = ImageStorageService.previewPathFor(savedPath);
      expect(File(previewPath).existsSync(), isTrue);

      final previewMat = cv.imdecode(
        await File(previewPath).readAsBytes(),
        cv.IMREAD_COLOR,
      );
      expect(previewMat.cols, lessThanOrEqualTo(ImageStorageService.previewMaxSidePx));
      expect(previewMat.rows, lessThanOrEqualTo(ImageStorageService.previewMaxSidePx));
      previewMat.dispose();

      expect(ImageStorageService.bestDisplayFile(savedPath).path, previewPath);

      await storage.deleteRoundMedia(7);
      expect(File(savedPath).existsSync(), isFalse);
      expect(File(previewPath).existsSync(), isFalse);
    });
  });

  group('AppSettingsStorage', () {
    test('lưu và đọc lại cài đặt offline', () async {
      final store = AppSettingsStorage(
        rootDirectoryProvider: () async => tempDir,
      );
      expect((await store.load()).detectorKind, DetectorKind.cv);

      await store.save(const AppSettings(
        detectorKind: DetectorKind.tflite,
        tfliteModelPath: '/data/yolo.tflite',
        minLaplacianVariance: 110,
        boundaryToleranceMm: 0.8,
      ));
      final loaded = await store.load();
      expect(loaded.detectorKind, DetectorKind.tflite);
      expect(loaded.tfliteModelPath, '/data/yolo.tflite');
      expect(loaded.minLaplacianVariance, 110);
      expect(loaded.boundaryToleranceMm, 0.8);
    });
  });

  group('MarkedTargetRenderer & ReportExportService (CSV / PDF tiếng Việt)', () {
    test('render ảnh đánh dấu và xuất CSV + PDF hợp lệ hoàn toàn offline',
        () async {
      final templateJson =
          File('assets/templates/concentric_default.json').readAsStringSync();
      final template = TargetTemplateJson.parse(templateJson);
      const analyzer = RoundAnalyzer();

      final holes = const [
        BulletHole(id: 'h1', center: Point2D(2, 3), confidence: 0.95),
        BulletHole(
          id: 'h2',
          center: Point2D(12.2, 0),
          confidence: 0.9,
        ), // liếm vạch 10
        BulletHole(
          id: 'h3',
          center: Point2D(-18, -5),
          confidence: 0.45,
          flags: {HoleFlag.suspectedOverlap},
        ),
        BulletHole(
          id: 'h4',
          center: Point2D(8, -14),
          source: HoleSource.manual,
        ),
      ];
      final analysis = analyzer.analyze(
        template: template,
        holes: holes,
        caliberMm: 5.56,
        rule: ScoringRule.inwardGauging,
        distanceM: 300,
        declaredShots: 5,
        clickSpec: const SightClickSpec(unit: ClickUnit.mil, valuePerClick: 0.1),
      );

      final rectJpeg = makeBlankJpeg(1000, 1000);
      final markedJpeg = await MarkedTargetRenderer.renderInIsolate(
        rectifiedJpeg: rectJpeg,
        template: template,
        analysis: analysis,
      );
      expect(markedJpeg.length, greaterThan(5000));

      final session = ShootingSession(
        id: 1,
        name: 'Kiểm tra bắn đạn thật 300m',
        distanceM: 300,
        templateId: template.id,
        templateJson: templateJson,
        caliberName: '5.56 mm',
        caliberMm: 5.56,
        shotsPerRound: 5,
        rule: ScoringRule.inwardGauging,
        weatherNote: 'Nắng nhẹ, gió ngang',
        clickUnit: ClickUnit.mil,
        clickValue: 0.1,
        createdAt: DateTime(2026, 12, 27, 9, 30),
      );
      final round = ShotRound(
        id: 10,
        sessionId: 1,
        shooterId: 1,
        roundNumber: 1,
        declaredShots: 5,
        status: RoundStatus.verified,
        holes: holes,
        totalScore: analysis.totalScore,
        maxScore: analysis.maxPossibleScore,
        mpi: analysis.group?.mpi,
        extremeSpreadMm: analysis.group?.extremeSpreadMm,
        createdAt: DateTime(2026, 12, 27, 9, 35),
        verifiedAt: DateTime(2026, 12, 27, 9, 38),
      );
      const shooter = Shooter(
        id: 1,
        code: 'XT01',
        fullName: 'Nguyễn Văn Hùng',
        unit: 'Tiểu đội 2',
      );

      final exportSvc = ReportExportService(
        tempDirectoryProvider: () async => tempDir,
        loadFontAsset: (path) async {
          final bytes = await File(path).readAsBytes();
          return ByteData.sublistView(bytes);
        },
      );

      final items = [
        ExportableRound(
          round: round,
          analysis: analysis,
          shooter: shooter,
          markedImageBytes: markedJpeg,
        ),
      ];

      // 1. Kiểm tra CSV (UTF-8 BOM + nội dung tiếng Việt).
      final csvFile = await exportSvc.exportCsvFile(
        session: session,
        rounds: items,
      );
      final csvContent = await csvFile.readAsString();
      expect(csvContent.startsWith('\uFEFF'), isTrue);
      expect(csvContent, contains('Nguyễn Văn Hùng'));
      expect(csvContent, contains('Kiểm tra bắn đạn thật 300m'));
      expect(csvContent, contains('Đã chốt (VERIFIED)'));

      // 2. Kiểm tra PDF (header %PDF- và kích thước hợp lý chứa font + ảnh).
      final pdfFile = await exportSvc.exportPdfFile(
        session: session,
        rounds: items,
      );
      final pdfBytes = await pdfFile.readAsBytes();
      expect(pdfBytes.length, greaterThan(15000));
      expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
    });
  });
}
