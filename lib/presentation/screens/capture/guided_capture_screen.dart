import 'dart:convert';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/geometry/point2d.dart';
import '../../../data/templates/target_template_json.dart';
import '../../../data/vision/image_quality_checker.dart';
import '../../../data/vision/pipeline_models.dart';
import '../../../data/vision/target_vision_pipeline.dart';
import '../../../domain/entities/military_catalog.dart';
import '../../../domain/entities/session_models.dart';
import '../../../domain/entities/target_template.dart';
import '../../providers/providers.dart';

/// Màn hình chụp ảnh hướng dẫn:
///  * Loạt 1/10 của tấm bia: 2 bước (TRƯỚC khi bắn bia trống → SAU khi bắn).
///  * Loạt 2..10 của tấm bia: TỰ ĐỘNG nạp ảnh `after.jpg` của Loạt k-1 làm ảnh
///    TRƯỚC (Rolling Baseline) + bật sẵn Ghost Overlay → chỉ cần chụp 1 ảnh SAU!
///  * Lưu riêng bộ ảnh cho từng loạt (đảm bảo lưu đủ >= 10 tấm hình cho 10 loạt).
class GuidedCaptureScreen extends ConsumerStatefulWidget {
  const GuidedCaptureScreen({
    super.key,
    required this.sessionId,
    required this.roundId,
  });

  final int sessionId;
  final int roundId;

  @override
  ConsumerState<GuidedCaptureScreen> createState() =>
      _GuidedCaptureScreenState();
}

class _GuidedCaptureScreenState extends ConsumerState<GuidedCaptureScreen> {
  ShootingSession? _session;
  ShotRound? _round;
  TargetTemplate? _template;
  List<PreviousHole> _previousHoles = const [];

  CameraController? _cameraController;
  String? _cameraError;
  bool _cameraReady = false;

  Uint8List? _baselineBytes;
  Uint8List? _afterBytes;
  bool _usingAutoRollingBaseline = false;
  double _ghostOpacity = 0.40;

  bool _checkingQuality = false;
  bool _processing = false;
  String _statusText = '';

  final _picker = ImagePicker();

  bool get _isAfterStep => _baselineBytes != null;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final s =
        await ref.read(sessionRepositoryProvider).getById(widget.sessionId);
    final round =
        await ref.read(roundRepositoryProvider).getById(widget.roundId);
    if (!mounted) return;
    if (s == null || round == null) {
      setState(() => _cameraError = 'Không tìm thấy buổi bắn hoặc loạt bắn.');
      return;
    }
    _session = s;
    _round = round;

    // Chọn đúng mẫu bia theo vị trí bia (slot) của loạt này.
    final slot = s.courseSlots.firstWhere(
      (sl) => sl.slotIndex == round.targetSlotIndex,
      orElse: () => s.courseSlots.first,
    );
    final allTemplates = await ref.read(templateRepositoryProvider).loadAll();
    _template = allTemplates.firstWhere(
      (t) => t.id == slot.templateId,
      orElse: () => TargetTemplateJson.parse(s.templateJson),
    );

    // Nạp danh sách lỗ CŨ của các loạt trước trên cùng tấm bia giấy.
    _previousHoles = await ref.read(roundRepositoryProvider).loadPreviousHoles(
          sessionId: s.id,
          targetSheetNumber: round.targetSheetNumber,
          targetSlotIndex: round.targetSlotIndex,
          beforeSeriesNumber: round.seriesNumber,
        );

    // Tự động nạp ảnh TRƯỚC (từ loạt trước k-1 hoặc ảnh đang chụp dở).
    if (round.baselineImagePath != null) {
      try {
        _baselineBytes = await ref
            .read(imageStorageProvider)
            .readBytes(round.baselineImagePath!);
        if (round.seriesNumber > 1) {
          _usingAutoRollingBaseline = true;
        }
      } catch (_) {}
    }
    if (mounted) setState(() {});

    await _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        if (!mounted) return;
        setState(() {
          _cameraError =
              'Chưa được cấp quyền Camera. Bạn có thể cấp quyền trong Cài đặt '
              'hoặc chọn ảnh từ Thư viện máy.';
        });
        return;
      }
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _cameraError =
              'Thiết bị không có camera khả dụng. Hãy dùng nút "Chọn từ Thư viện".';
        });
        return;
      }
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final ctrl = CameraController(
        back,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await ctrl.initialize();
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _cameraController = ctrl;
        _cameraReady = true;
        _cameraError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cameraError =
            'Không khởi động được camera ($e). Bạn vẫn có thể chọn ảnh từ Thư viện.';
      });
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _captureFromCamera() async {
    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized || _checkingQuality) return;
    try {
      final xfile = await ctrl.takePicture();
      final bytes = await xfile.readAsBytes();
      await _handleCapturedImage(bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi khi bấm chụp: $e')),
      );
    }
  }

  Future<void> _pickFromGallery() async {
    if (_checkingQuality || _processing) return;
    try {
      final xfile = await _picker.pickImage(source: ImageSource.gallery);
      if (xfile == null) return;
      final bytes = await xfile.readAsBytes();
      await _handleCapturedImage(bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không chọn được ảnh từ thư viện: $e')),
      );
    }
  }

  Future<void> _handleCapturedImage(Uint8List bytes) async {
    setState(() {
      _checkingQuality = true;
      _statusText = 'Đang kiểm tra chất lượng ảnh...';
    });
    ImageQualityReport report;
    try {
      final thresholds =
          ref.read(appSettingsProvider).value?.qualityThresholds ??
              const ImageQualityThresholds();
      report = await ImageQualityChecker.evaluateInIsolate(
        bytes,
        template: _template,
        thresholds: thresholds,
      );
    } catch (_) {
      report = const ImageQualityReport(
        blurVariance: 0,
        highlightRatio: 0,
        shadowRatio: 0,
        issues: [],
      );
    } finally {
      if (mounted) setState(() => _checkingQuality = false);
    }
    if (!mounted) return;

    if (!report.isAcceptable) {
      final useAnyway = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.warning_amber, color: Colors.amber),
              SizedBox(width: 8),
              Expanded(child: Text('Cảnh báo chất lượng ảnh')),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final issue in report.issues)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('• ${issue.message}'),
                ),
            ],
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Chụp lại'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Vẫn dùng'),
            ),
          ],
        ),
      );
      if (useAnyway != true) return;
    }

    if (!_isAfterStep) {
      setState(() {
        _baselineBytes = bytes;
        _usingAutoRollingBaseline = false;
      });
    } else {
      setState(() => _afterBytes = bytes);
      await _runPipeline();
    }
  }

  Future<void> _runPipeline() async {
    final s = _session;
    final r = _round;
    final t = _template;
    final base = _baselineBytes;
    final after = _afterBytes;
    if (s == null || r == null || t == null || base == null || after == null) {
      return;
    }

    setState(() {
      _processing = true;
      _statusText =
          'Đang căn chỉnh ảnh Loạt ${r.seriesNumber}/10 và tách lỗ mới khỏi ${_previousHoles.length} lỗ cũ...';
    });

    final storage = ref.read(imageStorageProvider);
    final roundRepo = ref.read(roundRepositoryProvider);
    try {
      // Lưu riêng cặp ảnh của chính loạt này (không ghi đè ảnh các loạt trước).
      final basePath =
          await storage.saveImage(widget.roundId, 'baseline.jpg', base);
      final afterPath =
          await storage.saveImage(widget.roundId, 'after.jpg', after);
      await roundRepo.updateImages(
        widget.roundId,
        baselineImagePath: basePath,
        afterImagePath: afterPath,
      );

      final detectorCfg =
          ref.read(appSettingsProvider).value?.detectorConfig ??
              const DetectorConfig();

      final result = await TargetVisionPipeline.process(
        VisionRequest(
          baselineBytes: base,
          afterBytes: after,
          template: t,
          caliberMm: s.caliberMm,
          declaredShots: r.declaredShots,
          previousHoles: _previousHoles,
          detector: detectorCfg,
        ),
      );

      final rectPath = await storage.saveImage(
        widget.roundId,
        'rectified.jpg',
        result.rectifiedAfterJpeg,
      );
      // Lưu thêm ảnh nền đã nắn phẳng để chế độ Soi Zoom 10x so sánh chớp Trước ↔ Sau.
      await storage.saveImage(
        widget.roundId,
        'rectified_baseline.jpg',
        result.rectifiedBaselineJpeg,
        generatePreview: false,
      );

      final cornersJson = jsonEncode({
        'baseline': _encodePoints(result.baselineCorners),
        'after': _encodePoints(result.afterCorners),
      });
      await roundRepo.updateImages(
        widget.roundId,
        rectifiedImagePath: rectPath,
        cornersJson: cornersJson,
      );
      await roundRepo.saveDraftHoles(widget.roundId, result.holes);

      if (!mounted) return;
      context.pushReplacement('/round/${widget.roundId}/review');
    } on CornersNotFoundFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
      context.pushReplacement('/round/${widget.roundId}/corners');
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _afterBytes = null;
      });
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Không xử lý được ảnh'),
          content: Text(e.message),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Đã hiểu'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _afterBytes = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi xử lý ảnh: $e')),
      );
    }
  }

  static List<List<double>> _encodePoints(List<Point2D> pts) => [
        for (final p in pts) [p.x, p.y],
      ];

  @override
  Widget build(BuildContext context) {
    final r = _round;
    final targetTitle = r == null
        ? ''
        : '${r.targetSlotName ?? 'Bia'} • Loạt ${r.seriesNumber}/${RangeRules.maxSeriesPerSheet}';
    final stepTitle = _isAfterStep
        ? 'Chụp SAU ($targetTitle)'
        : 'Bước 1/2: Chụp nền TRƯỚC ($targetTitle)';

    return Scaffold(
      appBar: AppBar(
        title: Text(stepTitle, style: const TextStyle(fontSize: 16)),
        actions: [
          if (_isAfterStep && !_processing)
            TextButton(
              onPressed: () => setState(() {
                _baselineBytes = null;
                _afterBytes = null;
                _usingAutoRollingBaseline = false;
              }),
              child: const Text('Đổi ảnh TRƯỚC'),
            ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                color: _isAfterStep
                    ? Colors.green.withValues(alpha: 0.2)
                    : Colors.blue.withValues(alpha: 0.2),
                child: Text(
                  _usingAutoRollingBaseline && r != null
                      ? '✓ Đã tự nạp ảnh Loạt ${r.seriesNumber - 1} làm nền (${_previousHoles.length} lỗ cũ sẽ tự triệt tiêu & bôi VÀNG). Chỉ cần căn khớp bóng mờ và chụp 1 ảnh SAU!'
                      : (_isAfterStep
                          ? 'Căn khớp bóng mờ của ảnh TRƯỚC để chỉ bắt 3 lỗ đạn MỚI (bôi ĐỎ).'
                          : 'Đứng cách bia 1–2 mét, căn 4 góc bảng bia lọt gọn trong khung lưới để chụp ảnh nền ban đầu.'),
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
              Expanded(
                child: Container(
                  color: Colors.black,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_cameraReady && _cameraController != null)
                        CameraPreview(_cameraController!)
                      else
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.no_photography,
                                    size: 56, color: Colors.white54),
                                const SizedBox(height: 12),
                                Text(
                                  _cameraError ?? 'Đang khởi động camera...',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white70),
                                ),
                                if (_cameraError != null) ...[
                                  const SizedBox(height: 12),
                                  OutlinedButton(
                                    onPressed: openAppSettings,
                                    child: const Text('Mở cài đặt quyền'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      if (_isAfterStep && _baselineBytes != null)
                        IgnorePointer(
                          child: Opacity(
                            opacity: _ghostOpacity,
                            child: Image.memory(
                              _baselineBytes!,
                              fit: BoxFit.contain,
                              gaplessPlayback: true,
                            ),
                          ),
                        ),
                      const IgnorePointer(
                        child: CustomPaint(painter: _TargetGuidePainter()),
                      ),
                    ],
                  ),
                ),
              ),
              if (_isAfterStep)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Row(
                    children: [
                      const Text('Độ mờ ảnh TRƯỚC:'),
                      Expanded(
                        child: Slider(
                          value: _ghostOpacity,
                          min: 0.0,
                          max: 0.85,
                          onChanged: (v) => setState(() => _ghostOpacity = v),
                        ),
                      ),
                      Text('${(_ghostOpacity * 100).round()}%'),
                    ],
                  ),
                ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const ValueKey('btn_pick_gallery'),
                          onPressed: _pickFromGallery,
                          icon: const Icon(Icons.photo_library),
                          label: const Text('Chọn từ Thư viện'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          key: const ValueKey('btn_capture'),
                          onPressed: _cameraReady ? _captureFromCamera : null,
                          icon: const Icon(Icons.camera),
                          label: Text(_isAfterStep ? 'Chụp SAU' : 'Chụp TRƯỚC'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_checkingQuality || _processing)
            Container(
              color: Colors.black.withValues(alpha: 0.72),
              child: Center(
                child: Card(
                  margin: const EdgeInsets.all(32),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(_statusText, textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TargetGuidePainter extends CustomPainter {
  const _TargetGuidePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final marginX = size.width * 0.10;
    final marginY = size.height * 0.12;
    final rect = Rect.fromLTRB(
      marginX,
      marginY,
      size.width - marginX,
      size.height - marginY,
    );

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawRect(rect, gridPaint);

    final cx = rect.center.dx;
    final cy = rect.center.dy;
    canvas.drawLine(Offset(cx - 18, cy), Offset(cx + 18, cy), gridPaint);
    canvas.drawLine(Offset(cx, cy - 18), Offset(cx, cy + 18), gridPaint);

    final cornerPaint = Paint()
      ..color = Colors.lightGreenAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;
    const arm = 28.0;
    canvas.drawLine(rect.topLeft, rect.topLeft.translate(arm, 0), cornerPaint);
    canvas.drawLine(rect.topLeft, rect.topLeft.translate(0, arm), cornerPaint);
    canvas.drawLine(
        rect.topRight, rect.topRight.translate(-arm, 0), cornerPaint);
    canvas.drawLine(
        rect.topRight, rect.topRight.translate(0, arm), cornerPaint);
    canvas.drawLine(
        rect.bottomRight, rect.bottomRight.translate(-arm, 0), cornerPaint);
    canvas.drawLine(
        rect.bottomRight, rect.bottomRight.translate(0, -arm), cornerPaint);
    canvas.drawLine(
        rect.bottomLeft, rect.bottomLeft.translate(arm, 0), cornerPaint);
    canvas.drawLine(
        rect.bottomLeft, rect.bottomLeft.translate(0, -arm), cornerPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
