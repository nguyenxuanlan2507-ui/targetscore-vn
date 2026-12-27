import 'dart:typed_data';

/// Ảnh dạng buffer thô (row-major, xen kẽ kênh) để truyền an toàn qua Isolate
/// và qua ranh giới domain ↔ data mà không phụ thuộc kiểu `Mat` của OpenCV.
///
/// Ảnh màu dùng thứ tự kênh BGR (quy ước OpenCV); ảnh xám có [channels] = 1.
class PlanarImage {
  PlanarImage({
    required this.width,
    required this.height,
    required this.channels,
    required this.data,
  }) : assert(data.length == width * height * channels,
            'Kích thước buffer không khớp width*height*channels');

  final int width;
  final int height;
  final int channels;
  final Uint8List data;

  int indexOf(int x, int y) => (y * width + x) * channels;
}
