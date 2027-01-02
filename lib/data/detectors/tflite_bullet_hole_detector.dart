import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_litert/flutter_litert.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../core/error/app_failure.dart';
import '../../domain/detection/bullet_hole_detector.dart';
import '../../domain/detection/detection_models.dart';
import '../vision/mat_scope.dart';
import '../vision/vision_image_io.dart';

/// Cài đặt 2 của [BulletHoleDetector]: adapter cho model YOLOv8n / YOLOv11n
/// xuất sang `.tflite` (chạy hoàn toàn offline qua `flutter_litert`).
///
/// **KHÔNG kèm file model giả:** nếu [modelPath] chưa trỏ tới file `.tflite`
/// có thật, hàm [detect] sẽ ném [ModelNotAvailableFailure] với hướng dẫn tiếng
/// Việt rõ ràng để người dùng chọn bộ phát hiện CV hoặc nạp model tự huấn luyện.
class TfliteBulletHoleDetector implements BulletHoleDetector {
  TfliteBulletHoleDetector({
    required this.modelPath,
    this.confidenceThreshold = 0.35,
    this.iouThreshold = 0.50,
    this.targetClassIds = const {0},
  });

  final String? modelPath;
  final double confidenceThreshold;
  final double iouThreshold;

  /// Các chỉ số lớp biểu thị lỗ đạn (mặc định lớp `0` nếu model 1 lớp).
  final Set<int> targetClassIds;

  Interpreter? _interpreter;
  int _inputSize = 640;

  @override
  String get id => 'yolo_tflite';

  @override
  String get displayName => 'Edge AI (YOLO .tflite)';

  @override
  bool get requiresBaseline => false;

  Interpreter _ensureLoaded() {
    if (_interpreter != null) return _interpreter!;
    final path = modelPath;
    if (path == null || path.trim().isEmpty) {
      throw const ModelNotAvailableFailure(
        'Chưa chọn file model AI (.tflite). Hãy huấn luyện model theo hướng dẫn '
        'trong README và nạp file vào Cài đặt, hoặc chuyển sang bộ phát hiện '
        'Thị giác máy tính (OpenCV).',
      );
    }
    final file = File(path);
    if (!file.existsSync() || file.lengthSync() < 1024) {
      throw ModelNotAvailableFailure(
        'Không tìm thấy file model AI hợp lệ tại "$path". '
        'Hãy kiểm tra lại đường dẫn hoặc dùng bộ phát hiện OpenCV.',
      );
    }
    try {
      final interpreter = Interpreter.fromFile(file);
      final inShape = interpreter.getInputTensor(0).shape;
      if (inShape.length != 4 || inShape[1] != inShape[2] || inShape[3] != 3) {
        interpreter.close();
        throw ModelNotAvailableFailure(
          'Model "$path" có kích thước đầu vào $inShape không khớp chuẩn '
          'YOLO [1, N, N, 3].',
        );
      }
      _inputSize = inShape[1];
      _interpreter = interpreter;
      return interpreter;
    } on AppFailure {
      rethrow;
    } catch (e) {
      throw ModelNotAvailableFailure(
        'Không nạp được file model AI "$path": $e',
        cause: e,
      );
    }
  }

  @override
  Future<List<DetectedHole>> detect(DetectionInput input) async {
    final interpreter = _ensureLoaded();

    final scope = MatScope();
    try {
      final bgr = VisionImageIo.fromPlanar(input.after, scope);
      final rgb = scope.add(cv.cvtColor(bgr, cv.COLOR_BGR2RGB));
      final pad = _letterbox(rgb, _inputSize, scope);

      // Tạo tensor [1, H, W, 3] kiểu float32 chuẩn hoá 0..1.
      final floats = _matToFloat32Normalized(pad.image);
      final inputTensor = floats.reshape([1, _inputSize, _inputSize, 3]);

      final outShape = interpreter.getOutputTensor(0).shape;
      final outCount = outShape.fold<int>(1, (a, b) => a * b);
      final outBuf = Float32List(outCount);
      final outputTensor = outBuf.reshape(outShape);

      interpreter.run(inputTensor, outputTensor);

      final rawBoxes = decodeYoloOutput(
        output: outBuf,
        shape: outShape,
        inputSize: _inputSize,
        confidenceThreshold: confidenceThreshold,
        targetClassIds: targetClassIds,
      );
      final kept = nonMaxSuppression(rawBoxes, iouThreshold);

      final maskMat = VisionImageIo.fromPlanar(input.validMask, scope);
      final diffMat = VisionImageIo.fromPlanar(input.diff, scope);
      final useDiffFilter = input.baselineAligned != null;
      double diffFloor = 0;
      if (useDiffFilter) {
        final cap = (input.tuning.minDiffThreshold * 1.5).roundToDouble();
        final lowOnly = scope.add(
          cv.threshold(diffMat, cap, cap, cv.THRESH_TRUNC).$2,
        );
        final (mean, stddev) = cv.meanStdDev(lowOnly, mask: maskMat);
        diffFloor = math.max(14.0, mean.val1 + 2.5 * stddev.val1);
      }

      final singleAreaMm2 = math.pi * math.pow(input.caliberMm / 2.0, 2);
      final detected = <DetectedHole>[];
      for (final box in kept) {
        // Quy toạ độ từ letterbox về ảnh nắn phẳng gốc.
        final cx = (box.cx - pad.padX) / pad.scale;
        final cy = (box.cy - pad.padY) / pad.scale;
        final wPx = box.w / pad.scale;
        final hPx = box.h / pad.scale;

        // Lọc lai (Hybrid AI + Baseline-Diff): loại phát hiện ngoài mặt nạ hợp
        // lệ và loại lỗ cũ của loạt trước trên bia 10 loạt.
        if (!isBoxValidOnMaskAndDiff(
          cx: cx,
          cy: cy,
          wPx: wPx,
          hPx: hPx,
          validMask: maskMat,
          diffGray: useDiffFilter ? diffMat : null,
          minPeakDiff: diffFloor,
        )) {
          continue;
        }

        final wMm = wPx / input.pxPerMm;
        final hMm = hPx / input.pxPerMm;
        final areaMm2 = math.pi * (wMm / 2) * (hMm / 2);
        final areaRatio = areaMm2 / singleAreaMm2;
        final overlap = areaRatio > input.tuning.maxSingleAreaFactor;
        detected.add(
          DetectedHole(
            xPx: cx,
            yPx: cy,
            areaMm2: areaMm2,
            confidence: box.confidence,
            estimatedCount: overlap ? math.max(2, areaRatio.round()) : 1,
            suspectedOverlap: overlap,
          ),
        );
      }
      return detected;
    } finally {
      scope.dispose();
    }
  }

  /// Kiểm tra một phát hiện YOLO có nằm trong vùng bia hợp lệ và có tín hiệu
  /// thay đổi thực sự so với ảnh TRƯỚC (triệt tiêu lỗ cũ trong chuỗi 10 loạt).
  static bool isBoxValidOnMaskAndDiff({
    required double cx,
    required double cy,
    required double wPx,
    required double hPx,
    required cv.Mat validMask,
    cv.Mat? diffGray,
    double minPeakDiff = 14.0,
  }) {
    final ix = cx.round();
    final iy = cy.round();
    if (ix < 0 || ix >= validMask.cols || iy < 0 || iy >= validMask.rows) {
      return false;
    }
    if (validMask.atU8(iy, i1: ix) == 0) return false;
    if (diffGray == null) return true;

    final x0 = (cx - wPx * 0.4).floor().clamp(0, diffGray.cols - 1);
    final y0 = (cy - hPx * 0.4).floor().clamp(0, diffGray.rows - 1);
    final x1 = (cx + wPx * 0.4).ceil().clamp(x0 + 1, diffGray.cols);
    final y1 = (cy + hPx * 0.4).ceil().clamp(y0 + 1, diffGray.rows);
    final patch = diffGray.region(cv.Rect(x0, y0, x1 - x0, y1 - y0));
    try {
      final (_, maxVal, _, _) = cv.minMaxLoc(patch);
      return maxVal >= minPeakDiff;
    } finally {
      patch.dispose();
    }
  }

  /// Giải mã tensor đầu ra của YOLOv8/YOLOv11 `[1, 4+C, N]` hoặc `[1, N, 4+C]`
  /// (toạ độ hộp đã theo pixel của ảnh đầu vào [inputSize] hoặc chuẩn hoá 0..1).
  static List<YoloBox> decodeYoloOutput({
    required List<double> output,
    required List<int> shape,
    required int inputSize,
    required double confidenceThreshold,
    Set<int> targetClassIds = const {0},
    bool? channelsFirst,
  }) {
    if (shape.length != 3 || shape[0] != 1) {
      throw ModelNotAvailableFailure(
        'Định dạng tensor đầu ra model ($shape) chưa được hỗ trợ (cần 3 chiều [1, ...]).',
      );
    }
    final d1 = shape[1];
    final d2 = shape[2];
    // YOLOv8/v11 TFLite xuất mặc định [1, 4+C, N] (ví dụ [1, 5, 8400]); một số
    // export chuyển vị thành [1, N, 4+C].
    final transposed = channelsFirst ?? (d1 < d2);
    final channels = transposed ? d1 : d2;
    final anchors = transposed ? d2 : d1;
    if (channels < 5) return const [];

    double at(int anchor, int ch) =>
        transposed ? output[ch * anchors + anchor] : output[anchor * channels + ch];

    // Tự nhận biết model xuất toạ độ chuẩn hoá [0..1] hay pixel [0..inputSize].
    var maxCoord = 0.0;
    for (var i = 0; i < math.min(anchors, 64); i++) {
      maxCoord = math.max(maxCoord, math.max(at(i, 2), at(i, 3)));
    }
    final coordScale = maxCoord <= 1.5 ? inputSize.toDouble() : 1.0;

    final boxes = <YoloBox>[];
    for (var i = 0; i < anchors; i++) {
      var bestScore = -1.0;
      var bestClass = -1;
      for (var c = 4; c < channels; c++) {
        final s = at(i, c);
        if (s > bestScore) {
          bestScore = s;
          bestClass = c - 4;
        }
      }
      if (bestScore < confidenceThreshold) continue;
      if (targetClassIds.isNotEmpty && !targetClassIds.contains(bestClass)) {
        continue;
      }
      final w = at(i, 2) * coordScale;
      final h = at(i, 3) * coordScale;
      if (w <= 1 || h <= 1) continue;
      boxes.add(
        YoloBox(
          cx: at(i, 0) * coordScale,
          cy: at(i, 1) * coordScale,
          w: w,
          h: h,
          confidence: bestScore,
          classId: bestClass,
        ),
      );
    }
    return boxes;
  }

  static List<YoloBox> nonMaxSuppression(
    List<YoloBox> boxes,
    double iouThreshold,
  ) {
    final sorted = [...boxes]
      ..sort((a, b) => b.confidence.compareTo(a.confidence));
    final kept = <YoloBox>[];
    for (final candidate in sorted) {
      var suppressed = false;
      for (final prev in kept) {
        if (candidate.iou(prev) > iouThreshold) {
          suppressed = true;
          break;
        }
      }
      if (!suppressed) kept.add(candidate);
    }
    return kept;
  }

  static ({cv.Mat image, double scale, double padX, double padY}) _letterbox(
    cv.Mat rgb,
    int target,
    MatScope scope,
  ) {
    final scale = math.min(target / rgb.cols, target / rgb.rows);
    final nw = (rgb.cols * scale).round();
    final nh = (rgb.rows * scale).round();
    final resized = scope.add(cv.resize(rgb, (nw, nh)));
    final dx = (target - nw) ~/ 2;
    final dy = (target - nh) ~/ 2;
    final padded = scope.add(
      cv.copyMakeBorder(
        resized,
        dy,
        target - nh - dy,
        dx,
        target - nw - dx,
        cv.BORDER_CONSTANT,
        value: cv.Scalar.all(114),
      ),
    );
    return (
      image: padded,
      scale: scale,
      padX: dx.toDouble(),
      padY: dy.toDouble(),
    );
  }

  static Float32List _matToFloat32Normalized(cv.Mat mat) {
    final src = mat.isContinuous ? mat : mat.clone();
    final bytes = src.data;
    final out = Float32List(bytes.length);
    for (var i = 0; i < bytes.length; i++) {
      out[i] = bytes[i] / 255.0;
    }
    if (!identical(src, mat)) src.dispose();
    return out;
  }

  @override
  void dispose() {
    _interpreter?.close();
    _interpreter = null;
  }
}

class YoloBox {
  const YoloBox({
    required this.cx,
    required this.cy,
    required this.w,
    required this.h,
    required this.confidence,
    required this.classId,
  });

  final double cx;
  final double cy;
  final double w;
  final double h;
  final double confidence;
  final int classId;

  double get x1 => cx - w / 2;
  double get y1 => cy - h / 2;
  double get x2 => cx + w / 2;
  double get y2 => cy + h / 2;

  double iou(YoloBox other) {
    final ix1 = math.max(x1, other.x1);
    final iy1 = math.max(y1, other.y1);
    final ix2 = math.min(x2, other.x2);
    final iy2 = math.min(y2, other.y2);
    final iw = math.max(0.0, ix2 - ix1);
    final ih = math.max(0.0, iy2 - iy1);
    final inter = iw * ih;
    final union = w * h + other.w * other.h - inter;
    return union <= 0 ? 0 : inter / union;
  }
}
