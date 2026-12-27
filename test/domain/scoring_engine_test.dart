import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:targetscore_vn/core/geometry/point2d.dart';
import 'package:targetscore_vn/data/templates/target_template_json.dart';
import 'package:targetscore_vn/domain/entities/bullet_hole.dart';
import 'package:targetscore_vn/domain/entities/enums.dart';
import 'package:targetscore_vn/domain/entities/score_zone.dart';
import 'package:targetscore_vn/domain/entities/target_template.dart';
import 'package:targetscore_vn/domain/scoring/scoring_engine.dart';

/// Bia mặc định: vòng 10 = 10 mm, vòng 9 = 20 mm, ..., vòng 1 = 100 mm;
/// tâm phụ X = 5 mm.
TargetTemplate loadDefault() => TargetTemplateJson.parse(
    File('assets/templates/concentric_default.json').readAsStringSync());

BulletHole hole(double x, double y, {String id = 'h'}) =>
    BulletHole(id: id, center: Point2D(x, y));

/// Vùng vuông tâm (0,0), cạnh 2*half mm.
PolygonZone squareZone(String label, int score, double half) => PolygonZone(
      label: label,
      score: score,
      vertices: [
        Point2D(-half, -half),
        Point2D(half, -half),
        Point2D(half, half),
        Point2D(-half, half),
      ],
    );

void main() {
  const engine = ScoringEngine();
  late TargetTemplate template;

  setUpAll(() => template = loadDefault());

  group('Bia vòng tròn — chấm theo tâm (CENTER_ONLY)', () {
    test('trúng chính tâm: 10 điểm và vùng X', () {
      final s = engine.scoreShot(
        template: template,
        hole: hole(0, 0),
        caliberMm: 5.56,
        rule: ScoringRule.centerOnly,
      );
      expect(s.score, 10);
      expect(s.isInnerTen, isTrue);
      expect(s.isMiss, isFalse);
      expect(s.zoneLabel, '10');
    });

    test('tâm đúng trên vạch 10 (10 mm) vẫn tính 10, vượt 0.0001 mm thành 9', () {
      expect(
        engine
            .scoreShot(
                template: template,
                hole: hole(10, 0),
                caliberMm: 5.56,
                rule: ScoringRule.centerOnly)
            .score,
        10,
      );
      expect(
        engine
            .scoreShot(
                template: template,
                hole: hole(10.0001, 0),
                caliberMm: 5.56,
                rule: ScoringRule.centerOnly)
            .score,
        9,
      );
    });

    test('đạn trượt bia: ngoài vòng 1 → 0 điểm', () {
      final s = engine.scoreShot(
        template: template,
        hole: hole(120, 0),
        caliberMm: 5.56,
        rule: ScoringRule.centerOnly,
      );
      expect(s.score, 0);
      expect(s.isMiss, isTrue);
      expect(s.zoneLabel, isNull);
    });
  });

  group('Bia vòng tròn — liếm vạch (INWARD_GAUGING)', () {
    test('mép đạn chạm vạch 10 → được 10 dù tâm nằm vòng 9', () {
      // Đạn 5.56 mm → r = 2.78. Tâm cách 12.0 mm → mép trong ở 9.22 mm < 10.
      final s = engine.scoreShot(
        template: template,
        hole: hole(12.0, 0),
        caliberMm: 5.56,
        rule: ScoringRule.inwardGauging,
      );
      expect(s.score, 10);
      expect(s.centerScore, 9);
      expect(s.isLineBreaker, isTrue);
    });

    test('ranh giới chính xác: tâm ở 10 + r mm vẫn là 10; hơn 1e-4 mm thì thành 9', () {
      const r = 5.56 / 2;
      final touch = engine.scoreShot(
        template: template,
        hole: hole(10 + r, 0),
        caliberMm: 5.56,
        rule: ScoringRule.inwardGauging,
      );
      expect(touch.score, 10);

      final miss = engine.scoreShot(
        template: template,
        hole: hole(10 + r + 0.0001, 0),
        caliberMm: 5.56,
        rule: ScoringRule.inwardGauging,
      );
      expect(miss.score, 9);
      expect(miss.isLineBreaker, isFalse);
    });

    test('đạn liếm vạch ngoài cùng (vòng 1) không trúng bia khi cách xa hơn r', () {
      // Vòng 1 bán kính 100. Tâm 102 mm, r=2.78 → mép 99.22 < 100 → được 1 điểm.
      final inside = engine.scoreShot(
        template: template,
        hole: hole(0, -102),
        caliberMm: 5.56,
        rule: ScoringRule.inwardGauging,
      );
      expect(inside.score, 1);
      expect(inside.centerScore, 0);
      expect(inside.isLineBreaker, isTrue);

      // Tâm 103 mm → mép 100.22 > 100 → trượt.
      final out = engine.scoreShot(
        template: template,
        hole: hole(0, -103),
        caliberMm: 5.56,
        rule: ScoringRule.inwardGauging,
      );
      expect(out.score, 0);
    });

    test('cỡ đạn lớn hơn cho kết quả liếm vạch rộng hơn (9 mm vs 4.5 mm)', () {
      final big = engine.scoreShot(
        template: template,
        hole: hole(13.0, 0),
        caliberMm: 9.0,
        rule: ScoringRule.inwardGauging,
      ); // mép trong = 13 - 4.5 = 8.5 <= 10
      final small = engine.scoreShot(
        template: template,
        hole: hole(13.0, 0),
        caliberMm: 4.5,
        rule: ScoringRule.inwardGauging,
      ); // mép trong = 13 - 2.25 = 10.75 > 10
      expect(big.score, 10);
      expect(small.score, 9);
    });

    test('vùng X (tâm phụ): liếm vạch tính theo mép', () {
      // X radius 5. r = 2.78. Tâm ở 7.5 mm → mép 4.72 <= 5 → trong X.
      final s = engine.scoreShot(
        template: template,
        hole: hole(7.5, 0),
        caliberMm: 5.56,
        rule: ScoringRule.inwardGauging,
      );
      expect(s.isInnerTen, isTrue);
      final c = engine.scoreShot(
        template: template,
        hole: hole(7.5, 0),
        caliberMm: 5.56,
        rule: ScoringRule.centerOnly,
      );
      expect(c.isInnerTen, isFalse);
    });

    test('cờ "sát biên" khi dịch tâm trong sai số 0.5 mm làm đổi điểm', () {
      final near = engine.scoreShot(
        template: template,
        hole: hole(12.7, 0), // ranh giới ở 12.78 → cách 0.08 mm
        caliberMm: 5.56,
        rule: ScoringRule.inwardGauging,
      );
      expect(near.isNearBoundary, isTrue);

      final far = engine.scoreShot(
        template: template,
        hole: hole(15.0, 0), // giữa vòng 9: không sát biên nào trong 0.5 mm
        caliberMm: 5.56,
        rule: ScoringRule.inwardGauging,
      );
      expect(far.isNearBoundary, isFalse);
    });
  });

  group('Bia vòng tròn — nhiều viên', () {
    test('5 viên: tổng điểm, số vòng 10, số trượt, đánh số theo thứ tự', () {
      final holes = [
        hole(0, 0, id: 'a'), // 10, X
        hole(6, 8, id: 'b'), // d=10 → 10 (tâm đúng vạch, liếm vạch)
        hole(0, -25, id: 'c'), // d=25 → 8 (tâm); liếm: 22.22 > 20 → 8
        hole(-35, 0, id: 'd'), // d=35 → 7 (tâm); mép 32.22 > 30 → 7
        hole(140, 0, id: 'e'), // trượt
      ];
      final shots = engine.scoreHoles(
        template: template,
        holes: holes,
        caliberMm: 5.56,
        rule: ScoringRule.inwardGauging,
      );
      expect(shots.map((s) => s.score).toList(), [10, 10, 8, 7, 0]);
      expect(shots.map((s) => s.number).toList(), [1, 2, 3, 4, 5]);
      expect(shots.fold<int>(0, (a, s) => a + s.score), 35);
      expect(shots.last.isMiss, isTrue);
    });

    test('danh sách rỗng', () {
      expect(
        engine.scoreHoles(
          template: template,
          holes: const [],
          caliberMm: 5.56,
          rule: ScoringRule.centerOnly,
        ),
        isEmpty,
      );
    });
  });

  group('Bia đa giác', () {
    late TargetTemplate poly;
    setUp(() {
      poly = PolygonTemplate(
        id: 'test_poly',
        name: 'Test',
        description: '',
        widthMm: 500,
        heightMm: 500,
        zones: [
          // Cố tình khai báo không đúng thứ tự để kiểm tra việc tự sắp xếp.
          squareZone('9', 9, 30),
          squareZone('10', 10, 10),
        ],
      );
    });

    test('tự sắp xếp vùng theo điểm giảm dần', () {
      expect(poly.zones.first.score, 10);
      expect(poly.maxScore, 10);
    });

    test('tâm trong vùng 10 → 10; trong vùng 9 → 9; ngoài hết → 0', () {
      score(double x, double y, ScoringRule rule) => engine
          .scoreShot(
              template: poly, hole: hole(x, y), caliberMm: 4.0, rule: rule)
          .score;
      expect(score(0, 0, ScoringRule.centerOnly), 10);
      expect(score(20, 0, ScoringRule.centerOnly), 9);
      expect(score(50, 0, ScoringRule.centerOnly), 0);
    });

    test('liếm vạch polygon: cách vùng 10 đúng 1 mm, r = 2 → tính 10', () {
      final s = engine.scoreShot(
        template: poly,
        hole: hole(11, 0), // cách cạnh x=10 là 1 mm
        caliberMm: 4.0,
        rule: ScoringRule.inwardGauging,
      );
      expect(s.score, 10);
      expect(s.centerScore, 9);
      expect(s.isLineBreaker, isTrue);
    });

    test('liếm vạch polygon: cách vùng 10 là 2.5 mm, r = 2 → chỉ 9', () {
      final s = engine.scoreShot(
        template: poly,
        hole: hole(12.5, 0),
        caliberMm: 4.0,
        rule: ScoringRule.inwardGauging,
      );
      expect(s.score, 9);
    });

    test('liếm vạch ở góc đa giác dùng khoảng cách Euclid tới đỉnh', () {
      // Điểm (13, 14): khoảng cách tới đỉnh (10,10) = 5. r=2 → không chạm 10.
      final s = engine.scoreShot(
        template: poly,
        hole: hole(13, 14),
        caliberMm: 4.0,
        rule: ScoringRule.inwardGauging,
      );
      expect(s.score, 9);
      // Điểm (11.2, 11.2): khoảng cách tới (10,10) ≈ 1.697 ≤ 2 → 10.
      final t = engine.scoreShot(
        template: poly,
        hole: hole(11.2, 11.2),
        caliberMm: 4.0,
        rule: ScoringRule.inwardGauging,
      );
      expect(t.score, 10);
    });
  });

  group('Kiểm tra đầu vào', () {
    test('đường kính đạn không hợp lệ ném lỗi tiếng Việt', () {
      expect(
        () => engine.scoreShot(
          template: template,
          hole: hole(0, 0),
          caliberMm: 0,
          rule: ScoringRule.centerOnly,
        ),
        throwsA(isA<Exception>()),
      );
      expect(
        () => engine.scoreHoles(
          template: template,
          holes: [hole(0, 0)],
          caliberMm: -1,
          rule: ScoringRule.centerOnly,
        ),
        throwsA(isA<Exception>()),
      );
    });
  });
}
