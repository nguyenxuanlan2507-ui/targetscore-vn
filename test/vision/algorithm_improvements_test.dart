import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;
import 'package:targetscore_vn/core/geometry/point2d.dart';
import 'package:targetscore_vn/data/detectors/tflite_bullet_hole_detector.dart';
import 'package:targetscore_vn/data/templates/target_template_json.dart';
import 'package:targetscore_vn/data/vision/corner_detector.dart';
import 'package:targetscore_vn/data/vision/image_quality_checker.dart';
import 'package:targetscore_vn/data/vision/mat_scope.dart';
import 'package:targetscore_vn/data/vision/pipeline_models.dart';
import 'package:targetscore_vn/data/vision/pipeline_options.dart';
import 'package:targetscore_vn/data/vision/target_vision_pipeline.dart';
import 'package:targetscore_vn/domain/ballistics/group_statistics.dart';
import 'package:targetscore_vn/domain/ballistics/sight_adjustment.dart';
import 'package:targetscore_vn/domain/entities/bullet_hole.dart';
import 'package:targetscore_vn/domain/entities/enums.dart';
import 'package:targetscore_vn/domain/entities/target_template.dart';
import 'package:targetscore_vn/domain/scoring/score_evaluator.dart';
import 'package:targetscore_vn/domain/scoring/scoring_engine.dart';
import 'package:targetscore_vn/presentation/controllers/hitl_editor_controller.dart';
import 'package:targetscore_vn/presentation/utils/vi_formatters.dart';

Uint8List _encodeJpg(cv.Mat mat) {
  final (_, bytes) = cv.imencode('.jpg', mat);
  return Uint8List.fromList(bytes);
}

void main() {
  final concentricTemplate = TargetTemplateJson.parse(
    File('assets/templates/concentric_default.json').readAsStringSync(),
  );

  group('Cải tiến thuật toán Thị giác Máy tính', () {
    test('Bia quân sự nền xanh ô-liu trên nền cát sáng: bắt góc Otsu đảo & phát hiện đủ 3 lỗ',
        () async {
      final scope = MatScope();
      try {
        // Ảnh 1200×1200 nền cát sáng (BGR ~ 225, 232, 238), bia xanh quân sự
        // nằm giữa từ (200, 200) tới (1000, 1000) → 800×800 px = 250×250 mm (3.2 px/mm).
        final base = scope.add(
          cv.Mat.fromScalar(1200, 1200, cv.MatType.CV_8UC3, cv.Scalar(225, 232, 238)),
        );
        cv.rectangle(
          base,
          cv.Rect(200, 200, 800, 800),
          cv.Scalar(52, 108, 62), // xanh quân phục ô-liu
          thickness: cv.FILLED,
        );
        // Vẽ các vòng ngắm sáng để có đặc trưng đăng ký ORB.
        for (final r in [60, 120, 180, 240, 300]) {
          cv.circle(base, cv.Point(600, 600), r, cv.Scalar(215, 225, 215), thickness: 3);
        }
        cv.putText(
          base,
          'BIA SO 4',
          cv.Point(240, 260),
          cv.FONT_HERSHEY_SIMPLEX,
          1.2,
          cv.Scalar(220, 230, 220),
          thickness: 3,
        );
        cv.putText(
          base,
          'TRUNG DOAN 3',
          cv.Point(640, 960),
          cv.FONT_HERSHEY_SIMPLEX,
          1.0,
          cv.Scalar(220, 230, 220),
          thickness: 3,
        );

        final after = scope.add(base.clone());
        // 3 lỗ đạn 7.62 mm (~12 px bán kính) nhìn xuyên ra tấm lót carton nâu vàng.
        const holePx = [
          (600, 600), // tâm (0, 0)
          (696, 568), // (+30 mm, +10 mm)
          (536, 664), // (-20 mm, -20 mm)
        ];
        for (final (hx, hy) in holePx) {
          cv.circle(after, cv.Point(hx, hy), 13, cv.Scalar(85, 130, 175), thickness: cv.FILLED);
        }

        final outcome = await TargetVisionPipeline.processSync(
          VisionRequest(
            baselineBytes: _encodeJpg(base),
            afterBytes: _encodeJpg(after),
            template: concentricTemplate,
            caliberMm: 7.62,
            declaredShots: 3,
          ),
        );

        expect(outcome.isSuccess, isTrue, reason: outcome.errorMessage);
        final res = outcome.result!;
        expect(res.baselineCornerMethod, CornerMethod.quad);
        expect(res.holes, hasLength(3));
        expect(res.countCheck.isMatch, isTrue);
        // Xác nhận lỗ gần tâm (0, 0) được định vị chính xác < 2 mm.
        expect(
          res.holes.any((h) => h.center.distanceTo(Point2D.origin) < 2.0),
          isTrue,
        );
      } finally {
        scope.dispose();
      }
    });

    test('ArUco chịu lỗi 3/4 góc: vẫn tìm đúng 4 góc tờ bia khi 1 marker bị đạn bắn rách',
        () {
      final scope = MatScope();
      try {
        final baseConcentric = concentricTemplate as ConcentricTemplate;
        final arucoTemplate = ConcentricTemplate(
          id: 'aruco_test',
          name: 'Bia ArUco Test',
          description: 'Mẫu kiểm thử ArUco 3/4 góc',
          widthMm: 250,
          heightMm: 250,
          rings: baseConcentric.rings,
          aruco: const ArucoConfig(
            enabled: true,
            dictionary: 'DICT_4X4_50',
            markerIds: [0, 1, 2, 3],
            markerSizeMm: 25,
            marginMm: 10,
          ),
        );

        // Vẽ tờ bia 1000×1000 px (4 px/mm) đặt tại (100, 100) trên ảnh 1200×1200.
        final img = scope.add(
          cv.Mat.fromScalar(1200, 1200, cv.MatType.CV_8UC3, cv.Scalar(70, 90, 110)),
        );
        cv.rectangle(
          img,
          cv.Rect(100, 100, 1000, 1000),
          cv.Scalar(242, 242, 242),
          thickness: cv.FILLED,
        );

        final dict = scope.add(
          cv.ArucoDictionary.predefined(cv.PredefinedDictionaryType.DICT_4X4_50),
        );
        // Chỉ dán 3/4 marker (bỏ qua marker ID 2 ở góc BR — giả lập bị rách/che khuất!).
        final placements = [
          (0, 100 + 40, 100 + 40), // TL: margin 10mm = 40px
          (1, 100 + 1000 - 40 - 100, 100 + 40), // TR
          // Bỏ slot 2 (BR)
          (3, 100 + 40, 100 + 1000 - 40 - 100), // BL
        ];
        for (final (id, x0, y0) in placements) {
          final mGray = scope.add(dict.generateImageMarker(id, 100));
          final mBgr = scope.add(cv.cvtColor(mGray, cv.COLOR_GRAY2BGR));
          final roi = img.region(cv.Rect(x0, y0, 100, 100));
          mBgr.copyTo(roi);
          roi.dispose();
        }

        final detected = CornerDetector.detect(
          bgr: img,
          template: arucoTemplate,
          options: const PipelineOptions(),
          imageRole: 'after',
        );
        expect(detected.method, CornerMethod.aruco);
        // Cả 4 góc (kể cả góc BR bị mất marker!) phải khôi phục chuẩn xác < 3 px.
        const expected = [
          Point2D(100, 100),
          Point2D(1100, 100),
          Point2D(1100, 1100),
          Point2D(100, 1100),
        ];
        for (var i = 0; i < 4; i++) {
          expect(
            detected.points[i].distanceTo(expected[i]),
            lessThan(3.0),
            reason: 'Góc #$i bị lệch quá ngưỡng cho phép',
          );
        }
      } finally {
        scope.dispose();
      }
    });

    test('Hybrid AI + Baseline-Diff lọc bỏ lỗ cũ và phát hiện ngoài mặt nạ', () {
      final scope = MatScope();
      try {
        final mask = scope.add(
          cv.Mat.zeros(200, 200, cv.MatType.CV_8UC1),
        );
        cv.rectangle(mask, cv.Rect(20, 20, 160, 160), cv.Scalar.all(255), thickness: cv.FILLED);

        final diff = scope.add(cv.Mat.zeros(200, 200, cv.MatType.CV_8UC1));
        // Lỗ mới tại (100, 100) có tín hiệu diff mạnh = 110.
        cv.circle(diff, cv.Point(100, 100), 8, cv.Scalar.all(110), thickness: cv.FILLED);

        // 1. Lỗ mới nằm trong mask và có diff mạnh -> giữ lại.
        expect(
          TfliteBulletHoleDetector.isBoxValidOnMaskAndDiff(
            cx: 100,
            cy: 100,
            wPx: 18,
            hPx: 18,
            validMask: mask,
            diffGray: diff,
            minPeakDiff: 20,
          ),
          isTrue,
        );
        // 2. Lỗ cũ tại (60, 60): trong mask nhưng diff == 0 -> loại bỏ.
        expect(
          TfliteBulletHoleDetector.isBoxValidOnMaskAndDiff(
            cx: 60,
            cy: 60,
            wPx: 18,
            hPx: 18,
            validMask: mask,
            diffGray: diff,
            minPeakDiff: 20,
          ),
          isFalse,
        );
        // 3. Phát hiện ở rìa ngoài mask tại (5, 5) -> loại bỏ.
        expect(
          TfliteBulletHoleDetector.isBoxValidOnMaskAndDiff(
            cx: 5,
            cy: 5,
            wPx: 18,
            hPx: 18,
            validMask: mask,
            diffGray: diff,
            minPeakDiff: 20,
          ),
          isFalse,
        );
      } finally {
        scope.dispose();
      }
    });

    test('ImageQualityChecker đo phơi sáng ĐÚNG trong vùng tờ bia, không báo tối giả do nền đen',
        () {
      final scope = MatScope();
      try {
        // Ảnh 800×800 nền đen tuyền (>55% diện tích tối), nhưng tờ bia ở giữa
        // phơi sáng tốt (xám sáng 205) và có vòng ngắm sắc nét.
        final img = scope.add(
          cv.Mat.fromScalar(800, 800, cv.MatType.CV_8UC3, cv.Scalar(2, 2, 2)),
        );
        cv.rectangle(
          img,
          cv.Rect(160, 160, 480, 480),
          cv.Scalar(205, 205, 205),
          thickness: cv.FILLED,
        );
        for (final r in [40, 90, 140, 190]) {
          cv.circle(img, cv.Point(400, 400), r, cv.Scalar(35, 35, 35), thickness: 4);
        }

        final report = ImageQualityChecker.evaluate(
          _encodeJpg(img),
          template: concentricTemplate,
        );
        // Tỷ lệ tối TRONG tờ bia phải rất thấp (< 5%) chứ không phải > 55% do nền đen!
        expect(report.shadowRatio, lessThan(0.05));
        expect(
          report.issues.any((i) => i.kind == QualityIssueKind.underexposed),
          isFalse,
        );
      } finally {
        scope.dispose();
      }
    });

    test('Ảnh thật Bia số 4, 7, 10 trong more-iteam: bắt đúng khung hình bóng & phát hiện lỗ mới',
        () async {
      final fBia4Before = File('more-iteam/hinhbiaso4.jfif');
      final fBia4After = File('more-iteam/Inkedhinhbiaso4_saukhiban.jpg');
      final fBia7 = File('more-iteam/hinhbiaso7.jfif');
      final fBia10 = File('more-iteam/hinhbiaso10.jfif');
      if (!fBia4Before.existsSync() || !fBia4After.existsSync()) return;

      final bia4Template = TargetTemplateJson.parse(
        File('assets/templates/bia_so_4_reference.json').readAsStringSync(),
      );
      final biaChamTemplate = TargetTemplateJson.parse(
        File('assets/templates/bia_cham_reference.json').readAsStringSync(),
      );

      // 1. Chạy full pipeline trên cặp ảnh thật Bia số 4 (TRƯỚC vs SAU).
      final outcome = await TargetVisionPipeline.processSync(
        VisionRequest(
          baselineBytes: fBia4Before.readAsBytesSync(),
          afterBytes: fBia4After.readAsBytesSync(),
          template: bia4Template,
          caliberMm: 7.62,
          declaredShots: 1,
        ),
      );
      expect(outcome.isSuccess, isTrue, reason: outcome.errorMessage);
      final res = outcome.result!;
      expect(res.baselineCornerMethod, CornerMethod.quad);
      // Khung Bia số 4 thực phải gần vuông (tỷ lệ cạnh ~0.95-1.05, không méo hình thang!).
      final wTop = res.baselineCorners[0].distanceTo(res.baselineCorners[1]);
      final hLeft = res.baselineCorners[0].distanceTo(res.baselineCorners[3]);
      expect(wTop / hLeft, inInclusiveRange(0.85, 1.15));
      // Phát hiện chuẩn xác chấm lỗ mới trong thân bia (tọa độ ~(-120, -48) mm → vòng 8).
      final chestHole = res.holes.where(
        (h) => h.center.distanceTo(const Point2D(-120, -48)) < 8.0,
      );
      expect(chestHole, hasLength(1));
      final scored = const ScoringEngine().scoreShot(
        template: bia4Template,
        hole: chestHole.first,
        caliberMm: 7.62,
        rule: ScoringRule.inwardGauging,
      );
      expect(scored.score, 8);
      expect(ScoreEvaluator.gradeSingleShot5To10(scored.score), ScoreGrade.goodPlus);
      expect(ScoreEvaluator.gradeSingleShot5To10(scored.score).wordNote, 'Đạt');

      // 2. Kiểm tra bắt khung hình bóng trên ảnh thật Bia 7 & Bia 10.
      final scope = MatScope();
      try {
        if (fBia7.existsSync()) {
          final b7 = scope.add(cv.imdecode(fBia7.readAsBytesSync(), cv.IMREAD_COLOR));
          final c7 = CornerDetector.detect(
            bgr: b7,
            template: biaChamTemplate,
            options: const PipelineOptions(),
            imageRole: 'before',
          );
          expect(c7.points, hasLength(4));
        }
        if (fBia10.existsSync()) {
          final b10 = scope.add(cv.imdecode(fBia10.readAsBytesSync(), cv.IMREAD_COLOR));
          final c10 = CornerDetector.detect(
            bgr: b10,
            template: biaChamTemplate,
            options: const PipelineOptions(),
            imageRole: 'before',
          );
          expect(c10.points, hasLength(4));
        }
      } finally {
        scope.dispose();
      }
    });
  });

  group('Cải tiến HITL, Đạn đạo & Định dạng', () {
    test('splitHoleIntoTwo tự tách đúng phương dọc khi vùng chồng lỗ có axisAngleRad = π/2',
        () {
      final ctrl = HitlEditorController(
        template: concentricTemplate,
        caliberMm: 7.62,
        rule: ScoringRule.inwardGauging,
        distanceM: 100,
        declaredShots: 2,
        initialHoles: const [
          BulletHole(
            id: 'ov_v',
            center: Point2D(0, 0),
            flags: {HoleFlag.suspectedOverlap},
            axisAngleRad: math.pi / 2,
            axisLengthMm: 5.0,
          ),
        ],
      );

      ctrl.splitHoleIntoTwo('ov_v');
      expect(ctrl.state.holes, hasLength(2));
      final h1 = ctrl.state.holes[0];
      final h2 = ctrl.state.holes[1];
      // Tách theo trục dọc (Δx ≈ 0, Δy ≈ 5.0 mm).
      expect((h1.xMm - h2.xMm).abs(), lessThan(1e-6));
      expect((h1.yMm - h2.yMm).abs(), closeTo(5.0, 0.2));
    });

    test('GroupStatistics tính đúng độ tản ngang, dọc và độ lệch chuẩn bán kính',
        () {
      final stats = GroupStatistics.compute(const [
        Point2D(-10, -5),
        Point2D(10, -5),
        Point2D(0, 15),
      ])!;
      expect(stats.horizontalSpreadMm, closeTo(20.0, 1e-9));
      expect(stats.verticalSpreadMm, closeTo(20.0, 1e-9));
      expect(stats.radialStdDevMm, greaterThan(0));
    });

    test('ViFormatters không hiển thị "Chỉnh Trái 0.0 click" khi lệch cực nhỏ', () {
      const tiny = SightCorrection(
        windageClicks: 0.02,
        elevationClicks: 0.01,
        windageDirection: HorizontalDirection.left,
        elevationDirection: VerticalDirection.low,
      );
      expect(
        ViFormatters.describeSightCorrection(tiny),
        contains('Không cần chỉnh'),
      );
    });
  });
}
