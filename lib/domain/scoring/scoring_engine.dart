import '../../core/error/app_failure.dart';
import '../../core/geometry/point2d.dart';
import '../entities/bullet_hole.dart';
import '../entities/enums.dart';
import '../entities/score_zone.dart';
import '../entities/target_template.dart';
import 'scored_shot.dart';

/// Bộ máy chấm điểm từng viên đạn cho cả bia vòng tròn và bia đa giác.
///
/// Nguyên lý (thống nhất cho mọi loại vùng điểm):
///  * Vùng điểm có `signedDistance(p)` âm khi p nằm trong vùng.
///  * Lỗ đạn là đĩa bán kính `r = d_caliber / 2`.
///  * Liếm vạch: vùng bị chạm nếu `signedDistance(tâm) <= r`.
///  * Chỉ tính tâm: vùng bị chạm nếu `signedDistance(tâm) <= 0`.
///  * Điểm = điểm của vùng CAO NHẤT bị chạm; không chạm vùng nào = 0 (trượt).
class ScoringEngine {
  const ScoringEngine({this.boundaryToleranceMm = 0.5});

  /// Sai số đo vị trí (mm) dùng để gắn cờ "đạn sát biên".
  final double boundaryToleranceMm;

  /// Dung sai số học để không lỗi do sai số dấu phẩy động ở đúng biên.
  static const double _epsilon = 1e-9;

  ScoredShot scoreShot({
    required TargetTemplate template,
    required BulletHole hole,
    required double caliberMm,
    required ScoringRule rule,
    int number = 1,
  }) {
    _validateCaliber(caliberMm);
    final p = hole.center;
    final radius = caliberMm / 2;

    // Bán kính hiệu dụng "e": mép đạn thò vào vùng bao nhiêu thì tính là chạm.
    final effective = rule == ScoringRule.inwardGauging ? radius : 0.0;

    final hit = _hitZone(template, p, effective);
    final score = hit?.score ?? 0;
    final centerScore = _hitZone(template, p, 0)?.score ?? 0;

    final inner = template.innerTenZone;
    final isInnerTen =
        inner != null && inner.signedDistance(p) <= effective + _epsilon;

    final tolerance = boundaryToleranceMm;
    final scoreOuter = _hitZone(template, p, effective + tolerance)?.score ?? 0;
    final scoreInner = _hitZone(template, p, effective - tolerance)?.score ?? 0;
    final isNearBoundary = scoreOuter != score || scoreInner != score;

    final isLineBreaker =
        rule == ScoringRule.inwardGauging && score > centerScore;

    return ScoredShot(
      number: number,
      hole: hole,
      score: score,
      centerScore: centerScore,
      zoneLabel: hit?.label,
      isInnerTen: isInnerTen,
      isLineBreaker: isLineBreaker,
      isNearBoundary: isNearBoundary,
      distanceFromOriginMm: p.distanceTo(Point2D.origin),
    );
  }

  /// Chấm điểm toàn bộ danh sách lỗ, đánh số viên theo thứ tự danh sách.
  List<ScoredShot> scoreHoles({
    required TargetTemplate template,
    required List<BulletHole> holes,
    required double caliberMm,
    required ScoringRule rule,
  }) {
    _validateCaliber(caliberMm);
    return [
      for (var i = 0; i < holes.length; i++)
        scoreShot(
          template: template,
          hole: holes[i],
          caliberMm: caliberMm,
          rule: rule,
          number: i + 1,
        ),
    ];
  }

  /// Vùng điểm cao nhất bị chạm khi bán kính hiệu dụng là [effective].
  ScoreZone? _hitZone(TargetTemplate template, Point2D p, double effective) {
    ScoreZone? best;
    for (final zone in template.zones) {
      if (zone.signedDistance(p) <= effective + _epsilon) {
        if (best == null || zone.score > best.score) best = zone;
      }
    }
    return best;
  }

  void _validateCaliber(double caliberMm) {
    if (!caliberMm.isFinite || caliberMm <= 0) {
      throw const InvalidInputFailure(
        'Đường kính đầu đạn phải là số dương (mm).',
      );
    }
  }
}
