import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../domain/entities/target_template.dart';
import 'corner_detector.dart';
import 'mat_scope.dart';
import 'pipeline_options.dart';

/// Ngưỡng kiểm tra chất lượng ảnh ngay sau khi bấm chụp (Guided Capture).
class ImageQualityThresholds {
  const ImageQualityThresholds({
    this.minLaplacianVariance = 80.0,
    this.maxHighlightRatio = 0.15,
    this.maxShadowRatio = 0.25,
    this.maxPerspectiveRatio = 1.65,
    this.minTargetAreaFraction = 0.12,
  });

  /// Phương sai Laplacian tối thiểu; dưới ngưỡng này → cảnh báo mờ nhòe.
  final double minLaplacianVariance;

  /// Tỷ lệ pixel gần bão hoà sáng (>= 250) tối đa trên vùng bia.
  final double maxHighlightRatio;

  /// Tỷ lệ pixel tối gắt (<= 10) tối đa trên vùng bia.
  final double maxShadowRatio;

  /// Tỷ lệ cạnh đối diện tối đa (đo độ nghiêng phối cảnh).
  final double maxPerspectiveRatio;

  /// Diện tích tờ bia tối thiểu so với toàn khung hình.
  final double minTargetAreaFraction;
}

enum QualityIssueKind { blurry, overexposed, underexposed, skewed }

class QualityIssue {
  const QualityIssue(this.kind, this.message);

  final QualityIssueKind kind;
  final String message;
}

class ImageQualityReport {
  const ImageQualityReport({
    required this.blurVariance,
    required this.highlightRatio,
    required this.shadowRatio,
    required this.issues,
    this.targetAreaFraction,
    this.perspectiveSkewRatio,
  });

  final double blurVariance;
  final double highlightRatio;
  final double shadowRatio;
  final double? targetAreaFraction;
  final double? perspectiveSkewRatio;
  final List<QualityIssue> issues;

  bool get isAcceptable => issues.isEmpty;
}

/// Kiểm tra chất lượng ảnh trước khi đưa vào pipeline (mờ, cháy sáng, tối,
/// lệch góc quá lớn). Khi có mẫu bia và nhận diện được khung bia, đo độ nét
/// và phơi sáng **trực tiếp trên vùng tờ bia** thay vì nền đất/trời xung quanh.
class ImageQualityChecker {
  const ImageQualityChecker._();

  static Future<ImageQualityReport> evaluateInIsolate(
    Uint8List imageBytes, {
    TargetTemplate? template,
    ImageQualityThresholds thresholds = const ImageQualityThresholds(),
  }) {
    return Isolate.run(
      () => evaluate(
        imageBytes,
        template: template,
        thresholds: thresholds,
      ),
    );
  }

  static ImageQualityReport evaluate(
    Uint8List imageBytes, {
    TargetTemplate? template,
    ImageQualityThresholds thresholds = const ImageQualityThresholds(),
  }) {
    final scope = MatScope();
    try {
      final bgr = scope.add(cv.imdecode(imageBytes, cv.IMREAD_COLOR));
      if (bgr.isEmpty) {
        return const ImageQualityReport(
          blurVariance: 0,
          highlightRatio: 0,
          shadowRatio: 0,
          issues: [QualityIssue(QualityIssueKind.blurry, 'Không đọc được ảnh.')],
        );
      }
      final longSide = math.max(bgr.cols, bgr.rows);
      final s = longSide > 800 ? 800.0 / longSide : 1.0;
      final small = s < 1.0
          ? scope.add(
              cv.resize(bgr, ((bgr.cols * s).round(), (bgr.rows * s).round())),
            )
          : bgr;

      final gray = scope.add(cv.cvtColor(small, cv.COLOR_BGR2GRAY));
      final totalPx = (gray.rows * gray.cols).toDouble();
      final issues = <QualityIssue>[];

      // 1. Thử tìm khung tờ bia trước để đo chất lượng ĐÚNG trên vùng giấy bia.
      double? areaFrac;
      double? skewRatio;
      cv.Mat? targetMask;
      double maskPx = totalPx;

      if (template != null) {
        try {
          final detected = CornerDetector.detect(
            bgr: small,
            template: template,
            options: const PipelineOptions(quadMinAreaFraction: 0.05),
            imageRole: 'after',
          );
          final q = detected.points;
          var area2 = 0.0;
          for (var i = 0; i < 4; i++) {
            final a = q[i];
            final b = q[(i + 1) % 4];
            area2 += a.x * b.y - b.x * a.y;
          }
          areaFrac = (area2.abs() / 2.0) / totalPx;
          final wTop = q[0].distanceTo(q[1]);
          final wBot = q[3].distanceTo(q[2]);
          final hLeft = q[0].distanceTo(q[3]);
          final hRight = q[1].distanceTo(q[2]);
          final rW = math.max(wTop, wBot) / math.max(math.min(wTop, wBot), 1.0);
          final rH =
              math.max(hLeft, hRight) / math.max(math.min(hLeft, hRight), 1.0);
          skewRatio = math.max(rW, rH);

          // Tạo mặt nạ vùng tờ bia để loại bỏ nền đất tối / bầu trời sáng gắt.
          final poly = scope.add(
            cv.VecVecPoint.fromList([
              [for (final p in q) cv.Point(p.x.round(), p.y.round())],
            ]),
          );
          final m = scope.add(
            cv.Mat.zeros(gray.rows, gray.cols, cv.MatType.CV_8UC1),
          );
          cv.fillPoly(m, poly, cv.Scalar.all(255));
          final nonZero = cv.countNonZero(m);
          if (nonZero > 400) {
            targetMask = m;
            maskPx = nonZero.toDouble();
          }

          if (areaFrac < thresholds.minTargetAreaFraction) {
            issues.add(
              QualityIssue(
                QualityIssueKind.skewed,
                'Bảng bia quá nhỏ trong khung hình (${(areaFrac * 100).toStringAsFixed(0)}%). '
                'Hãy tiến lại gần (1–2 mét) để bia phủ gọn lưới căn.',
              ),
            );
          } else if (skewRatio > thresholds.maxPerspectiveRatio) {
            issues.add(
              QualityIssue(
                QualityIssueKind.skewed,
                'Góc chụp bị nghiêng phối cảnh khá mạnh (tỷ lệ méo ${skewRatio.toStringAsFixed(2)}). '
                'Nên đứng thẳng chính diện hơn với mặt bia.',
              ),
            );
          }
        } catch (_) {
          issues.add(
            const QualityIssue(
              QualityIssueKind.skewed,
              'Chưa nhận diện rõ 4 góc bảng bia trong khung hình. '
              'Kiểm tra lại góc chụp hoặc bạn có thể tự kéo 4 góc sau.',
            ),
          );
        }
      }

      // 2. Đo độ nét (Laplacian variance) và tỷ lệ cháy sáng / tối trên vùng bia.
      final lap = scope.add(cv.laplacian(gray, cv.MatType.CV_64FC1.value));
      final (_, stddev) = targetMask != null
          ? cv.meanStdDev(lap, mask: targetMask)
          : cv.meanStdDev(lap);
      final blurVar = stddev.val1 * stddev.val1;

      final hiMat =
          scope.add(cv.threshold(gray, 249, 255, cv.THRESH_BINARY).$2);
      final loMat =
          scope.add(cv.threshold(gray, 10, 255, cv.THRESH_BINARY_INV).$2);
      if (targetMask != null) {
        cv.bitwiseAND(hiMat, targetMask, dst: hiMat);
        cv.bitwiseAND(loMat, targetMask, dst: loMat);
      }
      final hiRatio = cv.countNonZero(hiMat) / maskPx;
      final loRatio = cv.countNonZero(loMat) / maskPx;

      if (blurVar < thresholds.minLaplacianVariance) {
        issues.add(
          QualityIssue(
            QualityIssueKind.blurry,
            'Ảnh có dấu hiệu mờ nhòe (độ nét ${blurVar.toStringAsFixed(0)} '
            '< ${thresholds.minLaplacianVariance.toStringAsFixed(0)}). '
            'Nên giữ chắc máy và chụp lại.',
          ),
        );
      }
      if (hiRatio > thresholds.maxHighlightRatio) {
        issues.add(
          QualityIssue(
            QualityIssueKind.overexposed,
            'Vùng bia bị cháy sáng (${(hiRatio * 100).toStringAsFixed(0)}% vùng trắng gắt). '
            'Tránh nắng gắt chiếu thẳng vào giấy bia.',
          ),
        );
      }
      if (loRatio > thresholds.maxShadowRatio) {
        issues.add(
          QualityIssue(
            QualityIssueKind.underexposed,
            'Vùng bia quá tối hoặc ngược sáng (${(loRatio * 100).toStringAsFixed(0)}% vùng tối).',
          ),
        );
      }

      return ImageQualityReport(
        blurVariance: blurVar,
        highlightRatio: hiRatio,
        shadowRatio: loRatio,
        targetAreaFraction: areaFrac,
        perspectiveSkewRatio: skewRatio,
        issues: issues,
      );
    } finally {
      scope.dispose();
    }
  }
}
