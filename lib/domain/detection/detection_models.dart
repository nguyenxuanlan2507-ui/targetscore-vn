import 'planar_image.dart';

/// Tham số tinh chỉnh bộ phát hiện lỗ đạn bằng thị giác máy tính cổ điển.
class DetectionTuning {
  const DetectionTuning({
    this.minDiffThreshold = 22,
    this.maxDiffThreshold = 120,
    this.noiseSigmaFactor = 5.0,
    this.minAreaFactor = 0.30,
    this.maxSingleAreaFactor = 1.7,
    this.minCircularity = 0.45,
    this.minSolidity = 0.70,
    this.overlapSolidity = 0.88,
    this.overlapElongation = 1.45,
    this.maxCandidateAreaFactor = 12.0,
  });

  /// Cận dưới / cận trên của ngưỡng nhị phân ảnh hiệu (0..255).
  final double minDiffThreshold;
  final double maxDiffThreshold;

  /// Ngưỡng = trung bình + k × độ lệch chuẩn của nền (nhiễu), rồi kẹp trong
  /// [minDiffThreshold, maxDiffThreshold].
  final double noiseSigmaFactor;

  /// Diện tích ứng viên tối thiểu (so với diện tích 1 lỗ đạn tiêu chuẩn).
  final double minAreaFactor;

  /// Trên ngưỡng này (so với diện tích 1 lỗ) → gắn `SUSPECTED_OVERLAP`.
  /// Yêu cầu nghiệp vụ: 1.5x–1.8x.
  final double maxSingleAreaFactor;

  /// Ứng viên nhỏ hơn mức này về độ tròn (4πA/P²) bị loại (vết xước mảnh)
  /// trừ khi đủ lớn để là vết rách gộp.
  final double minCircularity;
  final double minSolidity;

  /// Độ đặc (solidity) thấp hơn mức này khi diện tích đã lớn → nghi chồng lỗ.
  final double overlapSolidity;

  /// Tỷ lệ trục dài/trục ngắn lớn hơn mức này → nghi chồng lỗ (hình thuôn).
  final double overlapElongation;

  /// Ứng viên lớn hơn mức này bị loại (vết rách lớn, vật thể lạ).
  final double maxCandidateAreaFactor;
}

/// Đầu vào của bộ phát hiện: ảnh ĐÃ nắn phẳng, căn chỉnh và chuẩn hóa sáng.
class DetectionInput {
  const DetectionInput({
    required this.after,
    required this.diff,
    required this.validMask,
    required this.pxPerMm,
    required this.caliberMm,
    this.baselineAligned,
    this.tuning = const DetectionTuning(),
  });

  /// Ảnh SAU khi bắn đã nắn phẳng (BGR). Dùng cho bộ phát hiện AI.
  final PlanarImage after;

  /// Ảnh TRƯỚC khi bắn đã căn chỉnh khớp ảnh sau (BGR). Có thể null khi không
  /// có ảnh baseline (chế độ chỉ ảnh sau — chỉ bộ AI mới hỗ trợ).
  final PlanarImage? baselineAligned;

  /// Ảnh hiệu tuyệt đối đã chuẩn hóa sáng (xám, 1 kênh).
  final PlanarImage diff;

  /// Mặt nạ vùng hợp lệ (xám 255 = được phép chứa lỗ đạn).
  final PlanarImage validMask;

  final double pxPerMm;
  final double caliberMm;
  final DetectionTuning tuning;
}

/// Một ứng viên lỗ đạn do bộ phát hiện trả về, toạ độ trên ảnh nắn phẳng (px).
class DetectedHole {
  const DetectedHole({
    required this.xPx,
    required this.yPx,
    required this.areaMm2,
    required this.confidence,
    this.circularity = 1,
    this.solidity = 1,
    this.estimatedCount = 1,
    this.suspectedOverlap = false,
    this.axisAngleRad,
    this.axisLengthMm,
  });

  final double xPx;
  final double yPx;
  final double areaMm2;

  /// Độ tin cậy 0..1.
  final double confidence;
  final double circularity;
  final double solidity;

  /// Ước lượng số viên trong ứng viên (≥ 2 khi nghi chồng lỗ).
  final int estimatedCount;
  final bool suspectedOverlap;

  /// Hướng trục dài của ứng viên (radian, hệ ảnh) — gợi ý hướng "Tách làm 2 lỗ".
  final double? axisAngleRad;

  /// Chiều dài trục dài (mm).
  final double? axisLengthMm;
}
