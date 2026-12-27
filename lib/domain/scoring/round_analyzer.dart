import '../../core/error/app_failure.dart';
import '../../core/geometry/point2d.dart';
import '../ballistics/angular_units.dart';
import '../ballistics/group_statistics.dart';
import '../ballistics/impact_offset.dart';
import '../ballistics/sight_adjustment.dart';
import '../entities/bullet_hole.dart';
import '../entities/enums.dart';
import '../entities/target_template.dart';
import 'scored_shot.dart';
import 'scoring_engine.dart';

/// Đối chiếu số lỗ đạn xác nhận với số viên khai báo của lượt bắn.
class ShotCountCheck {
  const ShotCountCheck({required this.declared, required this.detected});

  final int declared;
  final int detected;

  /// Số lỗ chênh lệch (dương = dư, âm = thiếu).
  int get difference => detected - declared;

  ShotCountStatus get status {
    if (detected == declared) return ShotCountStatus.match;
    return detected < declared
        ? ShotCountStatus.missing
        : ShotCountStatus.extra;
  }

  bool get isMatch => status == ShotCountStatus.match;
}

/// Tổng hợp kết quả một lượt bắn: điểm, thống kê nhóm, quy đổi MOA/MIL.
class RoundAnalysis {
  const RoundAnalysis({
    required this.shots,
    required this.totalScore,
    required this.maxPossibleScore,
    required this.tenCount,
    required this.innerTenCount,
    required this.missCount,
    required this.countCheck,
    required this.distanceM,
    required this.caliberMm,
    this.group,
    this.mpiOffset,
    this.extremeSpreadMil,
    this.extremeSpreadMoa,
    this.mpiOffsetMil,
    this.mpiOffsetMoa,
    this.sightCorrection,
  });

  final List<ScoredShot> shots;
  final int totalScore;

  /// Điểm tối đa = số viên khai báo × điểm cao nhất của bia.
  final int maxPossibleScore;

  /// Số viên đạt điểm tối đa của bia (vòng 10).
  final int tenCount;

  /// Số viên trong vùng tâm phụ X / 10*.
  final int innerTenCount;
  final int missCount;
  final ShotCountCheck countCheck;
  final double distanceM;
  final double caliberMm;

  /// Thống kê nhóm; `null` nếu chưa có lỗ nào.
  final GroupStatistics? group;
  final ImpactOffset? mpiOffset;

  final double? extremeSpreadMil;
  final double? extremeSpreadMoa;

  /// Độ lệch MPI tổng hợp quy ra MIL / MOA.
  final double? mpiOffsetMil;
  final double? mpiOffsetMoa;

  /// Gợi ý chỉnh thước ngắm (null nếu người dùng không nhập thông số click).
  final SightCorrection? sightCorrection;
}

/// Phân tích trọn vẹn một lượt bắn đã được kiểm duyệt.
class RoundAnalyzer {
  const RoundAnalyzer({this.scoringEngine = const ScoringEngine()});

  final ScoringEngine scoringEngine;

  RoundAnalysis analyze({
    required TargetTemplate template,
    required List<BulletHole> holes,
    required double caliberMm,
    required ScoringRule rule,
    required double distanceM,
    required int declaredShots,
    SightClickSpec? clickSpec,
  }) {
    if (!distanceM.isFinite || distanceM <= 0) {
      throw const InvalidInputFailure('Cự ly bắn phải là số dương (mét).');
    }
    if (declaredShots < 0) {
      throw const InvalidInputFailure('Số viên khai báo không được âm.');
    }

    final shots = scoringEngine.scoreHoles(
      template: template,
      holes: holes,
      caliberMm: caliberMm,
      rule: rule,
    );

    final maxScore = template.maxScore;
    final total = shots.fold<int>(0, (sum, s) => sum + s.score);
    final tens = shots.where((s) => s.score == maxScore && maxScore > 0).length;
    final innerTens = shots.where((s) => s.isInnerTen).length;
    final misses = shots.where((s) => s.isMiss).length;

    final group = GroupStatistics.compute(
      [for (final s in shots) s.hole.center],
    );

    ImpactOffset? offset;
    double? spreadMil;
    double? spreadMoa;
    double? offsetMil;
    double? offsetMoa;
    SightCorrection? correction;

    if (group != null) {
      offset = ImpactOffset.fromMpi(group.mpi);
      spreadMil = AngularUnits.mmToMil(group.extremeSpreadMm, distanceM);
      spreadMoa = AngularUnits.mmToMoa(group.extremeSpreadMm, distanceM);
      offsetMil = AngularUnits.mmToMil(offset.radialMm, distanceM);
      offsetMoa = AngularUnits.mmToMoa(offset.radialMm, distanceM);
      if (clickSpec != null) {
        correction = SightCorrection.compute(
          mpi: group.mpi,
          distanceM: distanceM,
          spec: clickSpec,
        );
      }
    }

    return RoundAnalysis(
      shots: shots,
      totalScore: total,
      maxPossibleScore: declaredShots * maxScore,
      tenCount: tens,
      innerTenCount: innerTens,
      missCount: misses,
      countCheck: ShotCountCheck(declared: declaredShots, detected: holes.length),
      distanceM: distanceM,
      caliberMm: caliberMm,
      group: group,
      mpiOffset: offset,
      extremeSpreadMil: spreadMil,
      extremeSpreadMoa: spreadMoa,
      mpiOffsetMil: offsetMil,
      mpiOffsetMoa: offsetMoa,
      sightCorrection: correction,
    );
  }
}

/// Tiện ích: MPI của một danh sách toạ độ (null nếu rỗng).
Point2D? meanPointOfImpact(List<Point2D> centers) =>
    GroupStatistics.compute(centers)?.mpi;
