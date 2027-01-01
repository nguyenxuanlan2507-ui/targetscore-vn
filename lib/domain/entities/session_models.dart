import '../../core/geometry/point2d.dart';
import 'bullet_hole.dart';
import 'enums.dart';
import 'military_catalog.dart';

/// Xạ thủ.
class Shooter {
  const Shooter({
    required this.id,
    required this.code,
    required this.fullName,
    this.rank,
    this.unit,
  });

  final int id;

  /// Mã xạ thủ (duy nhất).
  final String code;
  final String fullName;

  /// Cấp bậc (vd: Binh nhất, Hạ sĩ, Trung uý...).
  final String? rank;

  /// Đơn vị / đội (vd: Đại đội 9, Trung đội 1...).
  final String? unit;
}

/// Buổi bắn: cấu hình dùng chung cho nhiều loạt bắn (và nhiều bia trong 1 loạt).
class ShootingSession {
  const ShootingSession({
    required this.id,
    required this.name,
    required this.distanceM,
    required this.templateId,
    required this.templateJson,
    required this.caliberName,
    required this.caliberMm,
    required this.shotsPerRound,
    required this.rule,
    required this.createdAt,
    this.weatherNote,
    this.clickUnit,
    this.clickValue,
    this.weaponCode,
    this.courseCode,
    this.courseSlotsJson,
  });

  final int id;
  final String name;

  /// Cự ly bắn (m).
  final double distanceM;
  final String templateId;

  /// Bản chụp (snapshot) JSON mẫu bia chính tại thời điểm tạo buổi bắn.
  final String templateJson;
  final String caliberName;
  final double caliberMm;
  final int shotsPerRound;
  final ScoringRule rule;
  final String? weatherNote;
  final ClickUnit? clickUnit;
  final double? clickValue;

  /// Loại súng (`STV380`, `K54`, `TRL`) và mã bài bắn (`bai_0`, `k54_bai_1`, `trl_bai_1`, ...).
  final String? weaponCode;
  final String? courseCode;

  /// Danh sách bia cấu hình của bài bắn dạng JSON (giữ nguyên cho cả Bài 3 tuỳ biến).
  final String? courseSlotsJson;

  final DateTime createdAt;

  WeaponType? get weapon => WeaponType.tryFromCode(weaponCode);

  /// Danh sách bia trong mỗi loạt bắn (fallback về 1 bia đơn cho buổi bắn cũ).
  List<CourseTargetSlot> get courseSlots {
    final decoded = CourseTargetSlot.decodeList(courseSlotsJson);
    if (decoded.isNotEmpty) return decoded;
    return [
      CourseTargetSlot(
        slotIndex: 0,
        targetCode: templateId,
        displayName: 'Bia chính',
        scoringMode: TargetScoringMode.ring5To10,
        templateId: templateId,
        shotsPerTarget: shotsPerRound,
      ),
    ];
  }
}

/// Một lượt chụp/chấm cho **1 tấm bia trong 1 loạt bắn** (`seriesNumber`: 1..10).
///
/// Mỗi bia bắn liên tục tối đa 10 loạt trên cùng một tấm giấy (`targetSheetNumber`),
/// mỗi loạt lưu riêng 1 bản ghi `ShotRound` và bộ ảnh gốc/đánh dấu (đủ >= 10 tấm
/// hình cho 10 loạt bắn). Khi thay bia mới, `targetSheetNumber` tăng lên +1 và
/// `seriesNumber` bắt đầu lại từ 1.
class ShotRound {
  const ShotRound({
    required this.id,
    required this.sessionId,
    required this.roundNumber,
    required this.declaredShots,
    required this.status,
    required this.createdAt,
    this.shooterId,
    this.seriesNumber = 1,
    this.targetSheetNumber = 1,
    this.targetSlotIndex = 0,
    this.targetSlotName,
    this.scoringMode = TargetScoringMode.ring5To10,
    this.baselineImagePath,
    this.afterImagePath,
    this.rectifiedImagePath,
    this.markedImagePath,
    this.cornersJson,
    this.holes = const [],
    this.totalScore,
    this.maxScore,
    this.mpi,
    this.extremeSpreadMm,
    this.verifiedAt,
  });

  final int id;
  final int sessionId;
  final int? shooterId;
  final int roundNumber;
  final int declaredShots;
  final RoundStatus status;

  /// Loạt bắn thứ mấy trên tấm bia hiện tại (`1 .. 10`).
  final int seriesNumber;

  /// Tấm bia giấy thứ mấy (`1, 2, ...` — tăng khi thay bia mới sau 10 loạt).
  final int targetSheetNumber;

  /// Vị trí bia trong bài bắn (`0 = Bia đầu tiên`, `1 = Bia thứ 2`...).
  final int targetSlotIndex;
  final String? targetSlotName;
  final TargetScoringMode scoringMode;

  final String? baselineImagePath;
  final String? afterImagePath;
  final String? rectifiedImagePath;
  final String? markedImagePath;

  /// 4 góc bia (toạ độ ảnh gốc) dạng JSON, phục vụ "Chỉnh lại 4 góc bia".
  final String? cornersJson;

  /// Danh sách lỗ đạn MỚI phát hiện/xác nhận trong loạt này (bôi ĐỎ).
  final List<BulletHole> holes;

  /// Các số liệu tổng hợp chỉ có giá trị khi [status] là `verified`.
  final int? totalScore;
  final int? maxScore;
  final Point2D? mpi;
  final double? extremeSpreadMm;
  final DateTime createdAt;
  final DateTime? verifiedAt;

  bool get isVerified => status == RoundStatus.verified;
  bool get isHitMissMode => scoringMode == TargetScoringMode.hitMiss;
}
