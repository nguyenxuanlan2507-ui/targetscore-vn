import 'package:flutter_test/flutter_test.dart';
import 'package:targetscore_vn/core/geometry/point2d.dart';
import 'package:targetscore_vn/core/geometry/polygon_math.dart';

void main() {
  group('Point2D', () {
    test('khoảng cách và chuẩn', () {
      expect(const Point2D(3, 4).norm, 5);
      expect(const Point2D(0, 0).distanceTo(const Point2D(-3, 4)), 5);
    });

    test('phép toán vector', () {
      expect(const Point2D(1, 2) + const Point2D(3, 4), const Point2D(4, 6));
      expect(const Point2D(5, 5) - const Point2D(2, 1), const Point2D(3, 4));
      expect(const Point2D(1, 2) * 3, const Point2D(3, 6));
    });
  });

  group('PolygonMath', () {
    final square = [
      const Point2D(-10, -10),
      const Point2D(10, -10),
      const Point2D(10, 10),
      const Point2D(-10, 10),
    ];

    test('điểm trong, ngoài, trên biên', () {
      expect(PolygonMath.containsPoint(square, const Point2D(0, 0)), isTrue);
      expect(PolygonMath.containsPoint(square, const Point2D(10, 0)), isTrue);
      expect(PolygonMath.containsPoint(square, const Point2D(10.001, 0)), isFalse);
      expect(PolygonMath.containsPoint(square, const Point2D(15, 15)), isFalse);
    });

    test('khoảng cách có dấu: âm trong, dương ngoài', () {
      expect(PolygonMath.signedDistance(square, const Point2D(0, 0)),
          closeTo(-10, 1e-12));
      expect(PolygonMath.signedDistance(square, const Point2D(13, 0)),
          closeTo(3, 1e-12));
      // Ngoài ở góc: khoảng cách tới đỉnh gần nhất (3-4-5).
      expect(PolygonMath.signedDistance(square, const Point2D(13, 14)),
          closeTo(5, 1e-12));
    });

    test('đa giác lõm (hình chữ L)', () {
      final lShape = [
        const Point2D(0, 0),
        const Point2D(20, 0),
        const Point2D(20, 10),
        const Point2D(10, 10),
        const Point2D(10, 20),
        const Point2D(0, 20),
      ];
      expect(PolygonMath.containsPoint(lShape, const Point2D(5, 15)), isTrue);
      expect(PolygonMath.containsPoint(lShape, const Point2D(15, 15)), isFalse);
      // Điểm (15,15) cách miền L đúng 5 mm (tới đỉnh (10,10)...: cạnh (10,10)-(20,10) => 5).
      expect(PolygonMath.signedDistance(lShape, const Point2D(15, 15)),
          closeTo(5, 1e-12));
    });

    test('diện tích', () {
      expect(PolygonMath.area(square), closeTo(400, 1e-9));
    });

    test('đoạn suy biến (2 đỉnh trùng nhau)', () {
      expect(
        PolygonMath.distancePointToSegment(
            const Point2D(3, 4), const Point2D(0, 0), const Point2D(0, 0)),
        5,
      );
    });
  });
}
