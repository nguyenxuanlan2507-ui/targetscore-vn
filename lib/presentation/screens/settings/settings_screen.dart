import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/storage/app_settings.dart';
import '../../../data/vision/pipeline_models.dart';
import '../../providers/providers.dart';
import '../../theme/app_theme.dart';

/// Màn hình cài đặt: chọn bộ phát hiện (OpenCV CV vs Edge AI .tflite),
/// ngưỡng kiểm tra chất lượng ảnh (Laplacian variance), sai số sát biên.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _modelPathCtrl = TextEditingController();
  bool _initialized = false;

  @override
  void dispose() {
    _modelPathCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(appSettingsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            TrungDoanLogo(size: 28, showGoldRing: false),
            SizedBox(width: 10),
            Text('Cài đặt hệ thống'),
          ],
        ),
      ),
      body: settingsAsync.when(
        data: (s) {
          if (!_initialized) {
            _modelPathCtrl.text = s.tfliteModelPath ?? '';
            _initialized = true;
          }
          final modelExists = s.tfliteModelPath != null &&
              s.tfliteModelPath!.trim().isNotEmpty &&
              File(s.tfliteModelPath!.trim()).existsSync();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Bộ phát hiện lỗ đạn (BulletHoleDetector)',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              SegmentedButton<DetectorKind>(
                segments: const [
                  ButtonSegment(
                    value: DetectorKind.cv,
                    label: Text('OpenCV (Mặc định)'),
                    icon: Icon(Icons.visibility),
                  ),
                  ButtonSegment(
                    value: DetectorKind.tflite,
                    label: Text('Edge AI (.tflite)'),
                    icon: Icon(Icons.memory),
                  ),
                ],
                selected: {s.detectorKind},
                onSelectionChanged: (sel) {
                  ref.read(appSettingsProvider.notifier).updateSettings(
                        s.copyWith(detectorKind: sel.first),
                      );
                },
              ),
              const SizedBox(height: 12),
              if (s.detectorKind == DetectorKind.tflite) ...[
                TextField(
                  controller: _modelPathCtrl,
                  decoration: InputDecoration(
                    labelText: 'Đường dẫn file model YOLO (.tflite)',
                    hintText: '/storage/emulated/0/Download/bullet_yolov11n.tflite',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      tooltip: 'Lưu đường dẫn',
                      icon: const Icon(Icons.save),
                      onPressed: () {
                        ref.read(appSettingsProvider.notifier).updateSettings(
                              s.copyWith(
                                tfliteModelPath: _modelPathCtrl.text.trim(),
                              ),
                            );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Đã lưu đường dẫn model AI.')),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: (modelExists ? Colors.green : Colors.amber)
                        .withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: modelExists ? Colors.green : Colors.amber),
                  ),
                  child: Text(
                    modelExists
                        ? 'Đã tìm thấy file model hợp lệ trên thiết bị.'
                        : 'Chưa có file model .tflite hợp lệ. Ứng dụng KHÔNG chứa model giả — '
                            'xem hướng dẫn huấn luyện YOLOv8n/v11n trong README hoặc chuyển lại OpenCV.',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ] else
                const Text(
                  'Đang dùng pipeline thị giác máy tính cổ điển (căn chỉnh ORB/Homography + '
                  'chuẩn hoá sáng + lọc hình học theo cỡ đạn). Hoạt động 100% offline.',
                  style: TextStyle(fontSize: 13),
                ),
              const Divider(height: 32),
              Text(
                'Kiểm soát chất lượng ảnh khi chụp',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Ngưỡng mờ nhòe (Laplacian variance): '
                '${s.minLaplacianVariance.toStringAsFixed(0)}',
              ),
              Slider(
                value: s.minLaplacianVariance.clamp(20, 250),
                min: 20,
                max: 250,
                divisions: 23,
                label: s.minLaplacianVariance.toStringAsFixed(0),
                onChanged: (v) {
                  ref.read(appSettingsProvider.notifier).updateSettings(
                        s.copyWith(minLaplacianVariance: v),
                      );
                },
              ),
              const SizedBox(height: 8),
              Text(
                'Ngưỡng cảnh báo đạn sát biên: '
                '${s.boundaryToleranceMm.toStringAsFixed(1)} mm',
              ),
              Slider(
                value: s.boundaryToleranceMm.clamp(0.1, 2.0),
                min: 0.1,
                max: 2.0,
                divisions: 19,
                label: '${s.boundaryToleranceMm.toStringAsFixed(1)} mm',
                onChanged: (v) {
                  ref.read(appSettingsProvider.notifier).updateSettings(
                        s.copyWith(boundaryToleranceMm: v),
                      );
                },
              ),
              const Divider(height: 32),
              OutlinedButton.icon(
                onPressed: () {
                  _modelPathCtrl.clear();
                  ref
                      .read(appSettingsProvider.notifier)
                      .updateSettings(const AppSettings());
                },
                icon: const Icon(Icons.restore),
                label: const Text('Khôi phục cài đặt mặc định'),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Lỗi đọc cài đặt: $e')),
      ),
    );
  }
}
