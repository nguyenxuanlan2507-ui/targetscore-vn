import 'point2d.dart';

/// Các phép toán hình học trên đa giác phục vụ chấm điểm bia vùng điểm.
class PolygonMath {
  const PolygonMath._();

  /// Khoảng cách ngắn nhất từ điểm [p] tới đoạn thẳng [a]-[b].
  static double distancePointToSegment(Point2D p, Point2D a, Point2D b) {
    final abx = b.x - a.x;
    final aby = b.y - a.y;
    final lengthSquared = abx * abx + aby * aby;
    if (lengthSquared == 0) {
      return p.distanceTo(a);
    }
    var t = ((p.x - a.x) * abx + (p.y - a.y) * aby) / lengthSquared;
    t = t.clamp(0.0, 1.0);
    final projection = Point2D(a.x + t * abx, a.y + t * aby);
    return p.distanceTo(projection);
  }

  /// Khoảng cách ngắn nhất từ [p] tới biên (các cạnh) của đa giác.
  static double distanceToBoundary(List<Point2D> polygon, Point2D p) {
    var best = double.infinity;
    for (var i = 0; i < polygon.length; i++) {
      final a = polygon[i];
      final b = polygon[(i + 1) % polygon.length];
      final d = distancePointToSegment(p, a, b);
      if (d < best) best = d;
    }
    return best;
  }

  /// Kiểm tra điểm nằm trong đa giác (thuật toán tia, hỗ trợ đa giác lõm).
  /// Điểm nằm đúng trên biên được coi là nằm trong.
  static bool containsPoint(List<Point2D> polygon, Point2D p) {
    if (distanceToBoundary(polygon, p) <= 1e-9) return true;
    var inside = false;
    for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      final a = polygon[i];
      final b = polygon[j];
      final crosses = (a.y > p.y) != (b.y > p.y);
      if (crosses &&
          p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x) {
        inside = !inside;
      }
    }
    return inside;
  }

  /// Khoảng cách có dấu tới đa giác: ÂM khi điểm nằm trong (độ sâu so với
  /// biên), DƯƠNG khi nằm ngoài (khoảng cách tới miền đa giác), 0 trên biên.
  static double signedDistance(List<Point2D> polygon, Point2D p) {
    final d = distanceToBoundary(polygon, p);
    return containsPoint(polygon, p) ? -d : d;
  }

  /// Diện tích đại số (shoelace) — dương nếu đa giác ngược chiều kim đồng hồ.
  static double signedArea(List<Point2D> polygon) {
    var sum = 0.0;
    for (var i = 0; i < polygon.length; i++) {
      final a = polygon[i];
      final b = polygon[(i + 1) % polygon.length];
      sum += a.x * b.y - b.x * a.y;
    }
    return sum / 2;
  }

  static double area(List<Point2D> polygon) => signedArea(polygon).abs();
}
