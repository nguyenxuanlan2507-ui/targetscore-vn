import '../../core/geometry/point2d.dart';
import '../entities/bullet_hole.dart';
import '../entities/caliber_preset.dart';
import '../entities/enums.dart';
import '../entities/military_catalog.dart';
import '../entities/session_models.dart';
import '../entities/target_template.dart';

/// Danh sách xạ thủ.
abstract class ShooterRepository {
  Stream<List<Shooter>> watchAll();
  Future<Shooter?> getById(int id);

  /// Thêm xạ thủ; ném `StorageFailure` nếu mã đã tồn tại.
  Future<int> add({
    required String code,
    required String fullName,
    String? rank,
    String? unit,
  });
  Future<void> update(Shooter shooter);
  Future<void> delete(int id);
}

/// Buổi bắn.
abstract class SessionRepository {
  Stream<List<ShootingSession>> watchAll();
  Future<ShootingSession?> getById(int id);
  Future<int> create({
    required String name,
    required double distanceM,
    required TargetTemplate template,
    required String templateJson,
    required CaliberPreset caliber,
    required int shotsPerRound,
    required ScoringRule rule,
    String? weatherNote,
    ClickUnit? clickUnit,
    double? clickValue,
    String? weaponCode,
    String? courseCode,
    String? courseSlotsJson,
  });

  /// Xoá buổi bắn cùng toàn bộ lượt bắn và lỗ đạn liên quan.
  Future<void> delete(int id);
}

/// Lượt bắn và lỗ đạn (hỗ trợ chu kỳ 10 loạt / 1 tấm bia & nhiều bia / 1 loạt).
abstract class RoundRepository {
  Stream<List<ShotRound>> watchBySession(int sessionId);
  Future<ShotRound?> getById(int id);

  /// Tạo lượt bắn mới ở trạng thái nháp; số thứ tự lượt tự tăng trong buổi.
  Future<int> createDraft({
    required int sessionId,
    required int declaredShots,
    int? shooterId,
    int seriesNumber = 1,
    int targetSheetNumber = 1,
    int targetSlotIndex = 0,
    String? targetSlotName,
    TargetScoringMode scoringMode = TargetScoringMode.ring5To10,
    String? baselineImagePath,
  });

  /// Lấy toàn bộ lỗ đạn CŨ (đã chốt `VERIFIED`) của các loạt trước
  /// (`seriesNumber < beforeSeriesNumber`) trên CÙNG tấm bia giấy
  /// (`sessionId`, `targetSheetNumber`, `targetSlotIndex`).
  Future<List<PreviousHole>> loadPreviousHoles({
    required int sessionId,
    required int targetSheetNumber,
    required int targetSlotIndex,
    required int beforeSeriesNumber,
  });

  /// Lấy lượt bắn mới nhất của một vị trí bia trong buổi bắn (phục vụ tự động
  /// nối tiếp ảnh nền Loạt `k-1` → Loạt `k` và đếm chu kỳ 10 loạt).
  Future<ShotRound?> findLatestForSlot({
    required int sessionId,
    required int targetSlotIndex,
  });

  Future<void> updateImages(
    int roundId, {
    String? baselineImagePath,
    String? afterImagePath,
    String? rectifiedImagePath,
    String? markedImagePath,
    String? cornersJson,
  });

  /// Lưu danh sách lỗ hiện tại (kết quả tự động / đang chỉnh) mà CHƯA chốt.
  Future<void> saveDraftHoles(int roundId, List<BulletHole> holes);

  /// Chốt điểm: lưu lỗ + số liệu tổng hợp và đặt trạng thái `VERIFIED`.
  /// Ném `StorageFailure` nếu lượt bắn không tồn tại.
  Future<void> verify(
    int roundId, {
    required List<BulletHole> holes,
    required List<int> holeScores,
    required int totalScore,
    required int maxScore,
    required Point2D? mpi,
    required double? extremeSpreadMm,
  });

  Future<void> delete(int id);
}

/// Mẫu bia do người dùng thêm (JSON lưu trong SQLite) + mẫu dựng sẵn.
abstract class TemplateRepository {
  /// Mẫu dựng sẵn trong assets + mẫu tuỳ chỉnh.
  Future<List<TargetTemplate>> loadAll();
  Future<TargetTemplate?> findById(String id);

  /// Lưu mẫu tuỳ chỉnh từ chuỗi JSON (đã kiểm tra hợp lệ trước khi lưu).
  Future<TargetTemplate> saveCustomFromJson(String json);
  Future<void> deleteCustom(String id);
}
