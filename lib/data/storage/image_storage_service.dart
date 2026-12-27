import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;
import 'package:path_provider/path_provider.dart';

import '../../core/error/app_failure.dart';
import '../vision/mat_scope.dart';
import '../vision/vision_image_io.dart';

/// Lưu trữ ảnh cục bộ (ảnh gốc + ảnh preview nén riêng chống tràn RAM).
class ImageStorageService {
  ImageStorageService({Future<Directory> Function()? rootDirectoryProvider})
      : _rootDirectoryProvider =
            rootDirectoryProvider ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _rootDirectoryProvider;

  static const int previewMaxSidePx = 1280;
  static const int previewJpegQuality = 80;

  Future<Directory> _roundDir(int roundId) async {
    final root = await _rootDirectoryProvider();
    final dir = Directory(
      '${root.path}${Platform.pathSeparator}targetscore_media'
      '${Platform.pathSeparator}round_$roundId',
    );
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Đường dẫn ảnh preview tương ứng với một đường dẫn ảnh gốc (nếu có).
  static String previewPathFor(String originalPath) {
    final dot = originalPath.lastIndexOf('.');
    if (dot <= 0) return '${originalPath}_preview.jpg';
    return '${originalPath.substring(0, dot)}_preview.jpg';
  }

  /// Trả về file preview nếu đã sinh, ngược lại trả file gốc.
  static File bestDisplayFile(String originalPath) {
    final preview = File(previewPathFor(originalPath));
    if (preview.existsSync()) return preview;
    return File(originalPath);
  }

  /// Lưu ảnh gốc [bytes] dưới tên [fileName] (vd `baseline.jpg`) và tạo bản
  /// preview nén nhỏ trong Isolate riêng để UI hiển thị mượt, không tốn RAM.
  Future<String> saveImage(
    int roundId,
    String fileName,
    Uint8List bytes, {
    bool generatePreview = true,
  }) async {
    if (bytes.isEmpty) {
      throw const StorageFailure('Dữ liệu ảnh rỗng, không thể lưu.');
    }
    try {
      final dir = await _roundDir(roundId);
      final fullPath = '${dir.path}${Platform.pathSeparator}$fileName';
      await File(fullPath).writeAsBytes(bytes, flush: true);

      if (generatePreview) {
        final previewBytes = await Isolate.run(
          () => _compressPreview(bytes, previewMaxSidePx, previewJpegQuality),
        );
        if (previewBytes != null) {
          await File(previewPathFor(fullPath))
              .writeAsBytes(previewBytes, flush: true);
        }
      }
      return fullPath;
    } catch (e) {
      throw StorageFailure('Không lưu được file ảnh "$fileName": $e', cause: e);
    }
  }

  /// Đọc bytes ảnh gốc từ đường dẫn đã lưu.
  Future<Uint8List> readBytes(String path) async {
    final file = File(path);
    if (!file.existsSync()) {
      throw StorageFailure('Không tìm thấy file ảnh tại "$path".');
    }
    try {
      return await file.readAsBytes();
    } catch (e) {
      throw StorageFailure('Không đọc được file ảnh: $e', cause: e);
    }
  }

  /// Xoá toàn bộ ảnh (gốc + preview) của một lượt bắn.
  Future<void> deleteRoundMedia(int roundId) async {
    try {
      final root = await _rootDirectoryProvider();
      final dir = Directory(
        '${root.path}${Platform.pathSeparator}targetscore_media'
        '${Platform.pathSeparator}round_$roundId',
      );
      if (dir.existsSync()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {
      // Không chặn luồng xoá DB nếu file đã bị xoá ngoài ứng dụng.
    }
  }

  static Uint8List? _compressPreview(
    Uint8List srcBytes,
    int maxSide,
    int quality,
  ) {
    final scope = MatScope();
    try {
      final img = scope.add(cv.imdecode(srcBytes, cv.IMREAD_COLOR));
      if (img.isEmpty) return null;
      final longSide = math.max(img.cols, img.rows);
      cv.Mat out = img;
      if (longSide > maxSide) {
        final scale = maxSide / longSide;
        out = scope.add(
          cv.resize(
            img,
            ((img.cols * scale).round(), (img.rows * scale).round()),
            interpolation: cv.INTER_AREA,
          ),
        );
      }
      return VisionImageIo.encodeJpeg(out, quality);
    } catch (_) {
      return null;
    } finally {
      scope.dispose();
    }
  }
}
