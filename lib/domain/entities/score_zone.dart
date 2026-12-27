import '../../core/geometry/point2d.dart';
import '../../core/geometry/polygon_math.dart';

/// Một vùng điểm trên bia (vòng tròn hoặc đa giác).
///
/// Mọi vùng cung cấp [signedDistance] — khoảng cách có dấu từ một điểm tới
/// biên vùng: ÂM khi nằm trong, DƯƠNG khi nằm ngoài. Nhờ đó cả hai luật chấm
/// điểm dùng chung một phép kiểm tra:
///  * Chỉ tính tâm  : trúng vùng khi `signedDistance(tâm) <= 0`.
///  * Liếm vạch     : trúng vùng khi `signedDistance(tâm) <= r` (r = bán kính
///    đầu đạn), tức mép lỗ đạn chạm hoặc lọt vào vùng.
abstract class ScoreZone {
  const ScoreZone({required this.score, required this.label});

  final int score;
  final String label;

  double signedDistance(Point2D p);
}

/// Vùng điểm hình tròn đồng tâm với gốc toạ độ bia.
class CircleZone extends ScoreZone {
  const CircleZone({
    required super.score,
    required super.label,
    required this.radiusMm,
  });

  final double radiusMm;

  @override
  double signedDistance(Point2D p) => p.norm - radiusMm;
}

/// Vùng điểm dạng đa giác (toạ độ mm, gốc tại điểm ngắm, y hướng lên).
class PolygonZone extends ScoreZone {
  const PolygonZone({
    required super.score,
    required super.label,
    required this.vertices,
  });

  final List<Point2D> vertices;

  @override
  double signedDistance(Point2D p) => PolygonMath.signedDistance(vertices, p);
}
