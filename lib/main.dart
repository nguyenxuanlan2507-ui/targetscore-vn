import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Giới hạn bộ nhớ đệm ảnh UI (80 MB / 60 ảnh) để tránh tràn RAM trên Android
  // tầm trung khi duyệt lịch sử nhiều lượt bắn.
  PaintingBinding.instance.imageCache
    ..maximumSize = 60
    ..maximumSizeBytes = 80 << 20;

  runApp(const ProviderScope(child: TargetScoreApp()));
}
