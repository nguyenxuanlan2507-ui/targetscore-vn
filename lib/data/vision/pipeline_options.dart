/// Tham số của pipeline xử lý ảnh. Mọi ngưỡng đều có thể cấu hình.
class PipelineOptions {
  const PipelineOptions({
    this.maxInputSidePx = 3000,
    this.maxRectifiedSidePx = 2000,
    this.maxPxPerMm = 10.0,
    this.illuminationSigmaMm = 10.0,
    this.diffSmoothSigmaMm = 0.35,
    this.edgeMarginMm = 3.0,
    this.orbFeatures = 3000,
    this.orbRatioTest = 0.75,
    this.minRegistrationInliers = 12,
    this.maxRegistrationScaleDeviation = 0.05,
    this.maxRegistrationRotationDeg = 5.0,
    this.maxRegistrationShiftFraction = 0.08,
    this.quadMinAreaFraction = 0.10,
    this.sheetAspectTolerance = 0.40,
    this.jpegQuality = 90,
  });

  /// Ảnh đầu vào lớn hơn cạnh dài này sẽ được thu nhỏ (chống tràn RAM).
  final int maxInputSidePx;

  /// Cạnh dài tối đa của ảnh bia sau khi nắn phẳng.
  final int maxRectifiedSidePx;

  /// Trần độ phân giải nắn phẳng (px/mm).
  final double maxPxPerMm;

  /// Bán kính (σ, mm) của bộ lọc nền khi chuẩn hoá chiếu sáng cục bộ.
  final double illuminationSigmaMm;

  /// Làm mịn ảnh hiệu (σ, mm) để giảm nhiễu hạt.
  final double diffSmoothSigmaMm;

  /// Vùng viền tờ bia (mm) bị loại khỏi mặt nạ vì méo / lẫn nền.
  final double edgeMarginMm;

  final int orbFeatures;
  final double orbRatioTest;
  final int minRegistrationInliers;
  final double maxRegistrationScaleDeviation;
  final double maxRegistrationRotationDeg;

  /// Dịch chuyển tối đa cho phép so với cạnh dài ảnh nắn phẳng.
  final double maxRegistrationShiftFraction;

  /// Tứ giác bia phải chiếm ít nhất tỷ lệ này diện tích ảnh.
  final double quadMinAreaFraction;

  /// Sai lệch tỷ lệ cạnh cho phép giữa tứ giác bắt được và tờ bia thật.
  final double sheetAspectTolerance;
  final int jpegQuality;
}
