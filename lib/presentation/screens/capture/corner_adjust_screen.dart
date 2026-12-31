import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/geometry/point2d.dart';
import '../../../data/templates/target_template_json.dart';
import '../../../data/vision/pipeline_models.dart';
import '../../../data/vision/target_vision_pipeline.dart';
import '../../../domain/entities/military_catalog.dart';
import '../../../domain/entities/session_models.dart';
import '../../../domain/entities/target_template.dart';
import '../../providers/providers.dart';

/// Màn hình kéo thủ công 4 góc bia (TL, TR, BR, BL) cho ảnh TRƯỚC và ảnh SAU,
/// rồi chạy lại nắn phẳng + phát hiện lỗ đạn.
class CornerAdjustScreen extends ConsumerStatefulWidget {
  const CornerAdjustScreen({super.key, required this.roundId});

  final int roundId;

  @override
  ConsumerState<CornerAdjustScreen> createState() => _CornerAdjustScreenState();
}

class _CornerAdjustScreenState extends ConsumerState<CornerAdjustScreen> {
  ShotRound? _round;
  ShootingSession? _session;
  TargetTemplate? _template;
  List<PreviousHole> _previousHoles = const [];

  Uint8List? _baseBytes;
  Uint8List? _afterBytes;
  Size _baseSize = const Size(1000, 1000);
  Size _afterSize = const Size(1000, 1000);

  List<Point2D> _baseCorners = const [];
  List<Point2D> _afterCorners = const [];

  bool _editingAfter = true;
  bool _loading = true;
  bool _running = false;
  int? _activeCorner;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final round = await ref.read(roundRepositoryProvider).getById(widget.roundId);
    if (round == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final session =
        await ref.read(sessionRepositoryProvider).getById(round.sessionId);
    if (session == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    final storage = ref.read(imageStorageProvider);
    final baseBytes = round.baselineImagePath != null
        ? await storage.readBytes(round.baselineImagePath!)
        : null;
    final afterBytes = round.afterImagePath != null
        ? await storage.readBytes(round.afterImagePath!)
        : null;

    final baseSize = baseBytes != null
        ? await _decodeSize(baseBytes)
        : const Size(1000, 1000);
    final afterSize = afterBytes != null
        ? await _decodeSize(afterBytes)
        : const Size(1000, 1000);

    List<Point2D> defaultCorners(Size sz) => [
          Point2D(sz.width * 0.15, sz.height * 0.15),
          Point2D(sz.width * 0.85, sz.height * 0.15),
          Point2D(sz.width * 0.85, sz.height * 0.85),
          Point2D(sz.width * 0.15, sz.height * 0.85),
        ];

    var baseCorners = defaultCorners(baseSize);
    var afterCorners = defaultCorners(afterSize);

    if (round.cornersJson != null) {
      try {
        final map = jsonDecode(round.cornersJson!) as Map<String, dynamic>;
        List<Point2D>? parseList(Object? raw) {
          if (raw is! List || raw.length != 4) return null;
          return [
            for (final p in raw)
              Point2D((p[0] as num).toDouble(), (p[1] as num).toDouble()),
          ];
        }

        baseCorners = parseList(map['baseline']) ?? baseCorners;
        afterCorners = parseList(map['after']) ?? afterCorners;
      } catch (_) {}
    }

    final slot = session.courseSlots.firstWhere(
      (sl) => sl.slotIndex == round.targetSlotIndex,
      orElse: () => session.courseSlots.first,
    );
    final allTemplates = await ref.read(templateRepositoryProvider).loadAll();
    final template = allTemplates.firstWhere(
      (t) => t.id == slot.templateId,
      orElse: () => TargetTemplateJson.parse(session.templateJson),
    );
    final prevHoles = await ref.read(roundRepositoryProvider).loadPreviousHoles(
          sessionId: session.id,
          targetSheetNumber: round.targetSheetNumber,
          targetSlotIndex: round.targetSlotIndex,
          beforeSeriesNumber: round.seriesNumber,
        );

    if (!mounted) return;
    setState(() {
      _round = round;
      _session = session;
      _template = template;
      _previousHoles = prevHoles;
      _baseBytes = baseBytes;
      _afterBytes = afterBytes;
      _baseSize = baseSize;
      _afterSize = afterSize;
      _baseCorners = baseCorners;
      _afterCorners = afterCorners;
      _loading = false;
    });
  }

  Future<Size> _decodeSize(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final sz = Size(frame.image.width.toDouble(), frame.image.height.toDouble());
    frame.image.dispose();
    codec.dispose();
    return sz;
  }

  Future<void> _rerunPipeline() async {
    final s = _session;
    final t = _template;
    final base = _baseBytes;
    final after = _afterBytes;
    if (s == null || t == null || base == null || after == null) return;

    setState(() => _running = true);
    try {
      final detectorCfg =
          ref.read(appSettingsProvider).value?.detectorConfig ??
              const DetectorConfig();
      final res = await TargetVisionPipeline.process(
        VisionRequest(
          baselineBytes: base,
          afterBytes: after,
          template: t,
          caliberMm: s.caliberMm,
          declaredShots: _round!.declaredShots,
          baselineCorners: _baseCorners,
          afterCorners: _afterCorners,
          previousHoles: _previousHoles,
          detector: detectorCfg,
        ),
      );
      final storage = ref.read(imageStorageProvider);
      final roundRepo = ref.read(roundRepositoryProvider);
      final rectPath = await storage.saveImage(
        widget.roundId,
        'rectified.jpg',
        res.rectifiedAfterJpeg,
      );
      await storage.saveImage(
        widget.roundId,
        'rectified_baseline.jpg',
        res.rectifiedBaselineJpeg,
        generatePreview: false,
      );
      final cornersJson = jsonEncode({
        'baseline': [for (final p in _baseCorners) [p.x, p.y]],
        'after': [for (final p in _afterCorners) [p.x, p.y]],
      });
      await roundRepo.updateImages(
        widget.roundId,
        rectifiedImagePath: rectPath,
        cornersJson: cornersJson,
      );
      await roundRepo.saveDraftHoles(widget.roundId, res.holes);
      if (!mounted) return;
      context.pushReplacement('/round/${widget.roundId}/review');
    } on AppFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final bytes = _editingAfter ? _afterBytes : _baseBytes;
    final imgSize = _editingAfter ? _afterSize : _baseSize;
    final corners = _editingAfter ? _afterCorners : _baseCorners;

    return Scaffold(
      appBar: AppBar(title: const Text('Chỉnh lại 4 góc bia')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Ảnh TRƯỚC')),
                ButtonSegment(value: true, label: Text('Ảnh SAU')),
              ],
              selected: {_editingAfter},
              onSelectionChanged: (s) => setState(() {
                _editingAfter = s.first;
                _activeCorner = null;
              }),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Kéo 4 điểm tròn về đúng 4 góc tờ giấy bia theo thứ tự: '
              '1 (Trên-Trái), 2 (Trên-Phải), 3 (Dưới-Phải), 4 (Dưới-Trái).',
              style: TextStyle(fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: bytes == null
                ? const Center(child: Text('Không có ảnh để chỉnh góc.'))
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final fitted = applyBoxFit(
                        BoxFit.contain,
                        imgSize,
                        constraints.biggest,
                      );
                      final dest = fitted.destination;
                      final offsetX = (constraints.maxWidth - dest.width) / 2;
                      final offsetY = (constraints.maxHeight - dest.height) / 2;
                      final scaleX = dest.width / imgSize.width;
                      final scaleY = dest.height / imgSize.height;

                      Offset imgToScreen(Point2D p) =>
                          Offset(offsetX + p.x * scaleX, offsetY + p.y * scaleY);
                      Point2D screenToImg(Offset o) => Point2D(
                            ((o.dx - offsetX) / scaleX)
                                .clamp(0.0, imgSize.width),
                            ((o.dy - offsetY) / scaleY)
                                .clamp(0.0, imgSize.height),
                          );

                      return GestureDetector(
                        onPanStart: (d) {
                          var best = -1;
                          var bestDist = 48.0;
                          for (var i = 0; i < corners.length; i++) {
                            final dist =
                                (imgToScreen(corners[i]) - d.localPosition)
                                    .distance;
                            if (dist < bestDist) {
                              bestDist = dist;
                              best = i;
                            }
                          }
                          if (best >= 0) setState(() => _activeCorner = best);
                        },
                        onPanUpdate: (d) {
                          final idx = _activeCorner;
                          if (idx == null) return;
                          final updated = List<Point2D>.from(corners);
                          updated[idx] = screenToImg(d.localPosition);
                          setState(() {
                            if (_editingAfter) {
                              _afterCorners = updated;
                            } else {
                              _baseCorners = updated;
                            }
                          });
                        },
                        onPanEnd: (_) => setState(() => _activeCorner = null),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Container(color: Colors.black),
                            Positioned(
                              left: offsetX,
                              top: offsetY,
                              width: dest.width,
                              height: dest.height,
                              child: Image.memory(bytes, fit: BoxFit.fill),
                            ),
                            CustomPaint(
                              painter: _QuadOverlayPainter(
                                screenPoints: [
                                  for (final p in corners) imgToScreen(p),
                                ],
                                activeIndex: _activeCorner,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _running ? null : _rerunPipeline,
                  icon: _running
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_fix_high),
                  label: const Text('Chạy lại nắn phẳng & phát hiện lỗ đạn'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuadOverlayPainter extends CustomPainter {
  const _QuadOverlayPainter({
    required this.screenPoints,
    this.activeIndex,
  });

  final List<Offset> screenPoints;
  final int? activeIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (screenPoints.length != 4) return;
    final linePaint = Paint()
      ..color = Colors.lightGreenAccent
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    final path = Path()..moveTo(screenPoints[0].dx, screenPoints[0].dy);
    for (var i = 1; i < 4; i++) {
      path.lineTo(screenPoints[i].dx, screenPoints[i].dy);
    }
    path.close();
    canvas.drawPath(path, linePaint);

    const labels = ['1:TL', '2:TR', '3:BR', '4:BL'];
    for (var i = 0; i < 4; i++) {
      final p = screenPoints[i];
      final active = i == activeIndex;
      canvas.drawCircle(
        p,
        active ? 20 : 14,
        Paint()
          ..color = (active ? Colors.amber : Colors.lightGreenAccent)
              .withValues(alpha: 0.35),
      );
      canvas.drawCircle(
        p,
        active ? 20 : 14,
        Paint()
          ..color = active ? Colors.amber : Colors.lightGreenAccent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            backgroundColor: Colors.black54,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, p + const Offset(14, -18));
    }
  }

  @override
  bool shouldRepaint(covariant _QuadOverlayPainter old) =>
      old.screenPoints != screenPoints || old.activeIndex != activeIndex;
}
