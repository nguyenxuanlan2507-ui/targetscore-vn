import '../../core/geometry/point2d.dart';
import 'bullet_hole.dart';
import 'enums.dart';

/// Xạ thủ.
class Shooter {
  const Shooter({
    required this.id,
    required this.code,
    required this.fullName,
    this.unit,
  });

  final int id;

  /// Mã xạ thủ (duy nhất).
  final String code;
  final String fullName;

  /// Đơn vị / đội.
  final String? unit;
}

/// Buổi bắn: cấu hình dùng chung cho nhiều lượt bắn.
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
  });

  final int id;
  final String name;

  /// Cự ly bắn (m).
  final double distanceM;
  final String templateId;

  /// Bản chụp (snapshot) JSON mẫu bia tại thời điểm tạo buổi bắn — giữ nguyên
  /// điểm số lịch sử dù sau này người dùng sửa file mẫu.
  final String templateJson;
  final String caliberName;
  final double caliberMm;
  final int shotsPerRound;
  final ScoringRule rule;
  final String? weatherNote;
  final ClickUnit? clickUnit;
  final double? clickValue;
  final DateTime createdAt;
}

/// Một lượt bắn (một cặp ảnh trước/sau và danh sách lỗ đạn).
class ShotRound {
  const ShotRound({
    required this.id,
    required this.sessionId,
    required this.roundNumber,
    required this.declaredShots,
    required this.status,
    required this.createdAt,
    this.shooterId,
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
  final String? baselineImagePath;
  final String? afterImagePath;
  final String? rectifiedImagePath;
  final String? markedImagePath;

  /// 4 góc bia (toạ độ ảnh gốc) dạng JSON, phục vụ "Chỉnh lại 4 góc bia".
  final String? cornersJson;
  final List<BulletHole> holes;

  /// Các số liệu tổng hợp chỉ có giá trị khi [status] là `verified`.
  final int? totalScore;
  final int? maxScore;
  final Point2D? mpi;
  final double? extremeSpreadMm;
  final DateTime createdAt;
  final DateTime? verifiedAt;

  bool get isVerified => status == RoundStatus.verified;
}
