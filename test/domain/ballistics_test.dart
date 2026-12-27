import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:targetscore_vn/core/geometry/point2d.dart';
import 'package:targetscore_vn/data/templates/target_template_json.dart';
import 'package:targetscore_vn/domain/ballistics/angular_units.dart';
import 'package:targetscore_vn/domain/ballistics/group_statistics.dart';
import 'package:targetscore_vn/domain/ballistics/impact_offset.dart';
import 'package:targetscore_vn/domain/ballistics/sight_adjustment.dart';
import 'package:targetscore_vn/domain/entities/bullet_hole.dart';
import 'package:targetscore_vn/domain/entities/enums.dart';
import 'package:targetscore_vn/domain/scoring/round_analyzer.dart';
import 'package:targetscore_vn/presentation/utils/vi_formatters.dart';

void main() {
  group('AngularUnits — MIL/MOA theo cự ly', () {
    test('1 MIL = 10 cm tại 100 m', () {
      expect(AngularUnits.mmToMil(100, 100), closeTo(1.0, 1e-12));
    });

    test('1 MIL tại 300 m = 30 cm, tại 500 m = 50 cm', () {
      expect(AngularUnits.mmPerMil(300), closeTo(300, 1e-9));
      expect(AngularUnits.mmPerMil(500), closeTo(500, 1e-9));
      expect(AngularUnits.mmToMil(100, 300), closeTo(1 / 3, 1e-12));
      expect(AngularUnits.mmToMil(100, 500), closeTo(0.2, 1e-12));
    });

    test('1 MOA ≈ 2.9089 cm tại 100 m, tỷ lệ theo cự ly', () {
      expect(AngularUnits.mmPerMoa(100), closeTo(29.089, 1e-9));
      expect(AngularUnits.mmPerMoa(300), closeTo(87.267, 1e-9));
      expect(AngularUnits.mmPerMoa(500), closeTo(145.445, 1e-9));
      expect(AngularUnits.mmToMoa(87.267, 300), closeTo(1.0, 1e-12));
    });

    test('quy đổi hai chiều nhất quán', () {
      for (final d in [100.0, 300.0, 500.0]) {
        expect(AngularUnits.mmToMil(AngularUnits.milToMm(2.5, d), d),
            closeTo(2.5, 1e-12));
        expect(AngularUnits.mmToMoa(AngularUnits.moaToMm(4.0, d), d),
            closeTo(4.0, 1e-12));
      }
    });

    test('cự ly không hợp lệ ném lỗi', () {
      expect(() => AngularUnits.mmPerMil(0), throwsA(isA<Exception>()));
      expect(() => AngularUnits.mmToMoa(10, -5), throwsA(isA<Exception>()));
    });
  });

  group('GroupStatistics', () {
    test('danh sách rỗng → null', () {
      expect(GroupStatistics.compute(const []), isNull);
    });

    test('1 viên: MPI = vị trí viên, ES = 0', () {
      final g = GroupStatistics.compute(const [Point2D(5, -3)])!;
      expect(g.mpi, const Point2D(5, -3));
      expect(g.extremeSpreadMm, 0);
      expect(g.spreadPair, isNull);
      expect(g.extremeSpreadOuterMm(5.56), 5.56);
    });

    test('hình vuông quanh tâm: MPI = (0,0), ES = đường chéo', () {
      final g = GroupStatistics.compute(const [
        Point2D(10, 10),
        Point2D(-10, 10),
        Point2D(-10, -10),
        Point2D(10, -10),
      ])!;
      expect(g.mpi.x, closeTo(0, 1e-12));
      expect(g.mpi.y, closeTo(0, 1e-12));
      expect(g.extremeSpreadMm, closeTo(28.2842712, 1e-6));
      expect(g.meanRadiusMm, closeTo(14.1421356, 1e-6));
      expect(g.extremeSpreadOuterMm(5.56), closeTo(28.2842712 + 5.56, 1e-6));
    });

    test('ES lấy cặp xa nhất, không phải cặp liền kề', () {
      final g = GroupStatistics.compute(const [
        Point2D(0, 0),
        Point2D(3, 0),
        Point2D(30, 40),
      ])!;
      expect(g.extremeSpreadMm, closeTo(50, 1e-12));
      expect(g.spreadPair, (0, 2));
    });
  });

  group('ImpactOffset & mô tả tiếng Việt', () {
    test('Lệch Phải 3.2 cm, Cao 1.8 cm', () {
      final o = ImpactOffset.fromMpi(const Point2D(32, 18));
      expect(o.horizontalDirection, HorizontalDirection.right);
      expect(o.verticalDirection, VerticalDirection.high);
      expect(ViFormatters.describeImpactOffset(o), 'Lệch Phải 3.2 cm, Cao 1.8 cm');
    });

    test('Lệch Trái / Thấp', () {
      final o = ImpactOffset.fromMpi(const Point2D(-45, -12));
      expect(ViFormatters.describeImpactOffset(o), 'Lệch Trái 4.5 cm, Thấp 1.2 cm');
    });

    test('chỉ lệch một hướng', () {
      expect(ViFormatters.describeImpactOffset(
          ImpactOffset.fromMpi(const Point2D(0, 25))), 'Lệch Cao 2.5 cm');
    });

    test('đúng tâm', () {
      expect(ViFormatters.describeImpactOffset(
          ImpactOffset.fromMpi(const Point2D(0, 0))), 'Đúng tâm');
    });
  });

  group('Gợi ý chỉnh thước ngắm', () {
    const mpi = Point2D(32, 18); // phải 3.2 cm, cao 1.8 cm

    test('0.1 MIL/click tại 100 m: 1 click = 1 cm → 3.2 click Trái, 1.8 click Xuống', () {
      final c = SightCorrection.compute(
        mpi: mpi,
        distanceM: 100,
        spec: const SightClickSpec(unit: ClickUnit.mil, valuePerClick: 0.1),
      );
      expect(c.windageClicks, closeTo(3.2, 1e-9));
      expect(c.elevationClicks, closeTo(1.8, 1e-9));
      expect(c.windageDirection, HorizontalDirection.left);
      expect(c.elevationDirection, VerticalDirection.low);
      expect(c.windageClicksRounded, 3);
      expect(c.elevationClicksRounded, 2);
    });

    test('0.1 MIL/click tại 300 m: 1 click = 3 cm', () {
      final c = SightCorrection.compute(
        mpi: mpi,
        distanceM: 300,
        spec: const SightClickSpec(unit: ClickUnit.mil, valuePerClick: 0.1),
      );
      expect(c.windageClicks, closeTo(32 / 30, 1e-9));
      expect(c.elevationClicks, closeTo(18 / 30, 1e-9));
    });

    test('1/4 MOA/click tại 100 m', () {
      final c = SightCorrection.compute(
        mpi: mpi,
        distanceM: 100,
        spec: const SightClickSpec(unit: ClickUnit.moa, valuePerClick: 0.25),
      );
      expect(c.windageClicks, closeTo(32 / (29.089 * 0.25), 1e-9));
    });

    test('cm/100m: 1 cm/click, tại 500 m 1 click = 5 cm', () {
      final c100 = SightCorrection.compute(
        mpi: mpi,
        distanceM: 100,
        spec: const SightClickSpec(unit: ClickUnit.cmPer100m, valuePerClick: 1),
      );
      expect(c100.windageClicks, closeTo(3.2, 1e-9));
      final c500 = SightCorrection.compute(
        mpi: mpi,
        distanceM: 500,
        spec: const SightClickSpec(unit: ClickUnit.cmPer100m, valuePerClick: 1),
      );
      expect(c500.windageClicks, closeTo(0.64, 1e-9));
    });

    test('MPI thấp & trái → chỉnh Phải, Lên', () {
      final c = SightCorrection.compute(
        mpi: const Point2D(-20, -10),
        distanceM: 100,
        spec: const SightClickSpec(unit: ClickUnit.mil, valuePerClick: 0.1),
      );
      expect(c.windageDirection, HorizontalDirection.right);
      expect(c.elevationDirection, VerticalDirection.high);
      expect(ViFormatters.describeSightCorrection(c),
          'Chỉnh Phải 2.0 click, Lên 1.0 click (Thông số tham khảo huấn luyện)');
    });

    test('MPI đúng tâm → không cần chỉnh', () {
      final c = SightCorrection.compute(
        mpi: Point2D.origin,
        distanceM: 100,
        spec: const SightClickSpec(unit: ClickUnit.mil, valuePerClick: 0.1),
      );
      expect(c.windageDirection, HorizontalDirection.centered);
      expect(ViFormatters.describeSightCorrection(c),
          'Không cần chỉnh (Thông số tham khảo huấn luyện)');
    });

    test('giá trị click không hợp lệ ném lỗi', () {
      expect(
        () => SightCorrection.compute(
          mpi: mpi,
          distanceM: 100,
          spec: const SightClickSpec(unit: ClickUnit.mil, valuePerClick: 0),
        ),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('RoundAnalyzer — tổng hợp lượt bắn', () {
    final template = TargetTemplateJson.parse(
        File('assets/templates/concentric_default.json').readAsStringSync());
    const analyzer = RoundAnalyzer();

    BulletHole h(String id, double x, double y) =>
        BulletHole(id: id, center: Point2D(x, y));

    test('lượt 5 viên tại 300 m: điểm, MPI, ES, MIL/MOA, số viên khớp', () {
      final holes = [
        h('1', 0, 0),
        h('2', 10, 0),
        h('3', -10, 0),
        h('4', 0, 10),
        h('5', 0, -10),
      ];
      final a = analyzer.analyze(
        template: template,
        holes: holes,
        caliberMm: 5.56,
        rule: ScoringRule.inwardGauging,
        distanceM: 300,
        declaredShots: 5,
        clickSpec: const SightClickSpec(unit: ClickUnit.mil, valuePerClick: 0.1),
      );
      expect(a.totalScore, 50);
      expect(a.maxPossibleScore, 50);
      expect(a.tenCount, 5);
      expect(a.innerTenCount, 1); // chỉ viên chính tâm; còn lại tâm ở 10 mm
      expect(a.missCount, 0);
      expect(a.group!.mpi.x, closeTo(0, 1e-12));
      expect(a.group!.extremeSpreadMm, closeTo(20, 1e-12));
      expect(a.extremeSpreadMil, closeTo(20 / 300, 1e-12));
      expect(a.extremeSpreadMoa, closeTo(20 / 87.267, 1e-9));
      expect(a.countCheck.status, ShotCountStatus.match);
      expect(a.sightCorrection!.windageDirection, HorizontalDirection.centered);
    });

    test('lượt có 1 viên trượt, 3 khai báo 4 → thiếu 1 lỗ', () {
      final a = analyzer.analyze(
        template: template,
        holes: [h('1', 0, 0), h('2', 25, 0), h('3', 300, 0)],
        caliberMm: 7.62,
        rule: ScoringRule.centerOnly,
        distanceM: 100,
        declaredShots: 4,
      );
      expect(a.shots.map((s) => s.score).toList(), [10, 8, 0]);
      expect(a.totalScore, 18);
      expect(a.maxPossibleScore, 40);
      expect(a.missCount, 1);
      expect(a.countCheck.status, ShotCountStatus.missing);
      expect(a.countCheck.difference, -1);
      expect(ViFormatters.describeShotCountCheck(a.countCheck),
          'Thiếu 1 lỗ (3/4): nghi trượt bia hoặc chồng lỗ.');
      expect(a.sightCorrection, isNull);
    });

    test('dư lỗ: 4 lỗ, khai báo 3 → cảnh báo dư', () {
      final a = analyzer.analyze(
        template: template,
        holes: [h('1', 0, 0), h('2', 1, 1), h('3', 2, 2), h('4', 3, 3)],
        caliberMm: 5.56,
        rule: ScoringRule.centerOnly,
        distanceM: 100,
        declaredShots: 3,
      );
      expect(a.countCheck.status, ShotCountStatus.extra);
      expect(ViFormatters.describeShotCountCheck(a.countCheck),
          'Dư 1 lỗ (4/3): nghi bóng đổ, vết rách cũ hoặc vật thể lạ.');
    });

    test('chưa có lỗ nào: không có thống kê nhóm', () {
      final a = analyzer.analyze(
        template: template,
        holes: const [],
        caliberMm: 5.56,
        rule: ScoringRule.centerOnly,
        distanceM: 100,
        declaredShots: 3,
      );
      expect(a.group, isNull);
      expect(a.mpiOffset, isNull);
      expect(a.totalScore, 0);
      expect(a.countCheck.status, ShotCountStatus.missing);
    });

    test('MPI lệch phải-cao ở 100/300/500 m quy đúng MIL', () {
      final holes = [h('1', 30, 40), h('2', 30, 40)]; // lệch 50 mm
      for (final entry in {100.0: 0.5, 300.0: 50 / 300, 500.0: 0.1}.entries) {
        final a = analyzer.analyze(
          template: template,
          holes: holes,
          caliberMm: 5.56,
          rule: ScoringRule.centerOnly,
          distanceM: entry.key,
          declaredShots: 2,
        );
        expect(a.mpiOffsetMil, closeTo(entry.value, 1e-12),
            reason: 'cự ly ${entry.key} m');
      }
    });

    test('cự ly không hợp lệ ném lỗi', () {
      expect(
        () => analyzer.analyze(
          template: template,
          holes: const [],
          caliberMm: 5.56,
          rule: ScoringRule.centerOnly,
          distanceM: 0,
          declaredShots: 1,
        ),
        throwsA(isA<Exception>()),
      );
    });
  });
}
