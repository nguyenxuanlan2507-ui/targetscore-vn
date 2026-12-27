import 'package:opencv_dart/opencv_dart.dart' as cv;

/// Gom các đối tượng native (Mat, Vec...) để giải phóng một lượt trong
/// `finally` — chống rò rỉ bộ nhớ native khi xử lý ảnh độ phân giải cao.
///
/// Dùng:
/// ```dart
/// final scope = MatScope();
/// try {
///   final gray = scope.add(cv.cvtColor(src, cv.COLOR_BGR2GRAY));
///   ...
/// } finally {
///   scope.dispose();
/// }
/// ```
class MatScope {
  final List<Object> _items = [];

  /// Đăng ký [object] (có phương thức `dispose()`), trả lại chính nó.
  T add<T extends Object>(T object) {
    _items.add(object);
    return object;
  }

  /// Giải phóng ngay một đối tượng đã đăng ký (để giảm đỉnh RAM giữa các bước).
  void release(Object object) {
    if (_items.remove(object)) {
      _disposeOne(object);
    }
  }

  int get length => _items.length;

  void dispose() {
    for (final o in _items.reversed) {
      _disposeOne(o);
    }
    _items.clear();
  }

  static void _disposeOne(Object o) {
    try {
      // ignore: avoid_dynamic_calls
      (o as dynamic).dispose();
    } catch (_) {
      // Đối tượng đã được giải phóng hoặc không có dispose — bỏ qua.
    }
  }
}

/// Mat cuối cùng nên giải phóng khi dùng ngoài scope.
extension MatSafeDispose on cv.Mat {
  void safeDispose() {
    if (!isDisposed) dispose();
  }
}
