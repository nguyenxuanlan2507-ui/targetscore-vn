import 'package:flutter_test/flutter_test.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

void main() {
  test('OpenCV native chạy được trên máy phát triển', () {
    final mat = cv.Mat.zeros(10, 20, cv.MatType.CV_8UC1);
    expect(mat.rows, 10);
    expect(mat.cols, 20);
    mat.dispose();
  });
}
