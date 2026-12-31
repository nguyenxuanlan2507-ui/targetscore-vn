import 'dart:typed_data';

import '../../core/geometry/point2d.dart';
import '../../domain/detection/detection_models.dart';
import '../../domain/entities/bullet_hole.dart';
import '../../domain/entities/military_catalog.dart';
import '../../domain/entities/target_template.dart';
import '../../domain/scoring/round_analyzer.dart';
import 'pipeline_options.dart';

/// Loại bộ phát hiện lỗ đạn.
enum DetectorKind {
  /// Thị giác máy tính cổ điển (mặc định, chạy thật không cần model).
  cv,

  /// Adapter YOLO `.tflite` (cần file model do người dùng tự huấn luyện).
  tflite,
}

/// Cấu hình bộ phát hiện — dữ liệu thuần để truyền qua Isolate; bộ phát hiện
/// thật được dựng BÊN TRONG isolate.
class DetectorConfig {
  const DetectorConfig({
    this.kind = DetectorKind.cv,
    this.modelPath,
    this.tuning = const DetectionTuning(),
    this.confidenceThreshold = 0.35,
    this.iouThreshold = 0.5,
  });

  final DetectorKind kind;
  final String? modelPath;
  final DetectionTuning tuning;

  /// Chỉ dùng cho bộ AI.
  final double confidenceThreshold;
  final double iouThreshold;
}

/// Cách bắt 4 góc bia.
enum CornerMethod {
  aruco('ArUco'),
  quad('Tự động nhận diện khung bia'),
  manual('Người dùng chỉnh tay');

  const CornerMethod(this.labelVi);

  final String labelVi;
}

/// Yêu cầu xử lý một lượt bắn (cặp ảnh trước / sau).
class VisionRequest {
  const VisionRequest({
    required this.baselineBytes,
    required this.afterBytes,
    required this.template,
    required this.caliberMm,
    required this.declaredShots,
    this.baselineCorners,
    this.afterCorners,
    this.previousHoles = const [],
    this.detector = const DetectorConfig(),
    this.options = const PipelineOptions(),
  });

  /// Ảnh gốc (JPEG/PNG) TRƯỚC khi bắn. Truyền bytes (không truyền Mat) để an
  /// toàn qua Isolate.
  final Uint8List baselineBytes;
  final Uint8List afterBytes;
  final TargetTemplate template;
  final double caliberMm;
  final int declaredShots;

  /// 4 góc do người dùng chỉnh tay (TL, TR, BR, BL), toạ độ pixel của ẢNH GỐC
  /// (chưa thu nhỏ). Null = tự động nhận diện.
  final List<Point2D>? baselineCorners;
  final List<Point2D>? afterCorners;

  /// Lỗ đạn CŨ từ các loạt trước trên CÙNG tấm bia (dùng để chống nhận nhầm
  /// mép rách lỗ cũ thành lỗ mới khi bắn liên tục 10 loạt/bia).
  final List<PreviousHole> previousHoles;
  final DetectorConfig detector;
  final PipelineOptions options;
}

/// Cảnh báo không gây dừng pipeline nhưng cần hiển thị cho người chấm.
class VisionWarning {
  const VisionWarning(this.code, this.message);

  final String code;

  /// Thông điệp tiếng Việt.
  final String message;
}

/// Thông tin căn chỉnh tinh giữa ảnh trước và ảnh sau.
class RegistrationInfo {
  const RegistrationInfo({
    required this.method,
    required this.success,
    this.inliers = 0,
    this.scale = 1,
    this.rotationDeg = 0,
    this.shiftPx = 0,
  });

  /// `orb`, `ecc` hoặc `none`.
  final String method;
  final bool success;
  final int inliers;
  final double scale;
  final double rotationDeg;
  final double shiftPx;
}

/// Kết quả pipeline.
class VisionResult {
  const VisionResult({
    required this.holes,
    required this.detectorId,
    required this.baselineCorners,
    required this.afterCorners,
    required this.baselineCornerMethod,
    required this.afterCornerMethod,
    required this.rectifiedAfterJpeg,
    required this.rectifiedBaselineJpeg,
    required this.rectifiedWidth,
    required this.rectifiedHeight,
    required this.pxPerMm,
    required this.registration,
    required this.warnings,
    required this.stageMillis,
    required this.countCheck,
    required this.estimatedShotCount,
  });

  /// Danh sách lỗ đạn (mm, gốc tại tâm bia, y hướng lên) — CHƯA được kiểm duyệt.
  final List<BulletHole> holes;
  final String detectorId;

  /// 4 góc (TL, TR, BR, BL) theo toạ độ pixel của ẢNH GỐC.
  final List<Point2D> baselineCorners;
  final List<Point2D> afterCorners;
  final CornerMethod baselineCornerMethod;
  final CornerMethod afterCornerMethod;

  final Uint8List rectifiedAfterJpeg;
  final Uint8List rectifiedBaselineJpeg;
  final int rectifiedWidth;
  final int rectifiedHeight;
  final double pxPerMm;
  final RegistrationInfo registration;
  final List<VisionWarning> warnings;

  /// Thời gian từng bước (ms): decode, corners, rectify, register, normalize,
  /// detect, total.
  final Map<String, int> stageMillis;

  /// Đối chiếu số lỗ phát hiện với số viên khai báo.
  final ShotCountCheck countCheck;

  /// Tổng số viên ước lượng (tính cả lỗ nghi chồng = 2+ viên).
  final int estimatedShotCount;
}

/// Kết quả bọc để truyền qua ranh giới Isolate mà vẫn giữ được thông điệp lỗi
/// tiếng Việt (exception tuỳ biến không luôn truyền được).
class VisionOutcome {
  const VisionOutcome.success(VisionResult this.result)
      : errorCode = null,
        errorMessage = null,
        errorImageRole = null;

  const VisionOutcome.failure({
    required String this.errorCode,
    required String this.errorMessage,
    this.errorImageRole,
  }) : result = null;

  final VisionResult? result;

  /// `decode`, `corners`, `model`, `processing`.
  final String? errorCode;
  final String? errorMessage;
  final String? errorImageRole;

  bool get isSuccess => result != null;
}
