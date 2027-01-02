import 'dart:math' as math;

import '../../core/geometry/point2d.dart';
import '../../domain/ballistics/sight_adjustment.dart';
import '../../domain/entities/bullet_hole.dart';
import '../../domain/entities/enums.dart';
import '../../domain/entities/target_template.dart';
import '../../domain/scoring/round_analyzer.dart';

/// Trạng thái và logic kiểm duyệt thủ công (Human-in-the-Loop) thuần Dart,
/// tách biệt khỏi widget để dễ kiểm thử đơn vị và cập nhật thời gian thực.
class HitlEditorState {
  const HitlEditorState({
    required this.holes,
    required this.analysis,
    this.selectedHoleId,
    this.addMode = false,
    this.dirty = false,
  });

  final List<BulletHole> holes;
  final RoundAnalysis analysis;
  final String? selectedHoleId;
  final bool addMode;
  final bool dirty;

  BulletHole? get selectedHole {
    if (selectedHoleId == null) return null;
    for (final h in holes) {
      if (h.id == selectedHoleId) return h;
    }
    return null;
  }
}

class HitlEditorController {
  HitlEditorController({
    required this.template,
    required this.caliberMm,
    required this.rule,
    required this.distanceM,
    required this.declaredShots,
    required List<BulletHole> initialHoles,
    this.clickSpec,
    this.analyzer = const RoundAnalyzer(),
  }) {
    _state = _rebuild(List<BulletHole>.from(initialHoles), dirty: false);
  }

  final TargetTemplate template;
  final double caliberMm;
  final ScoringRule rule;
  final double distanceM;
  final int declaredShots;
  final SightClickSpec? clickSpec;
  final RoundAnalyzer analyzer;

  int _manualSeq = 1;
  late HitlEditorState _state;

  HitlEditorState get state => _state;

  HitlEditorState _rebuild(
    List<BulletHole> holes, {
    String? selectedHoleId,
    bool? addMode,
    required bool dirty,
  }) {
    final analysis = analyzer.analyze(
      template: template,
      holes: holes,
      caliberMm: caliberMm,
      rule: rule,
      distanceM: distanceM,
      declaredShots: declaredShots,
      clickSpec: clickSpec,
    );
    return HitlEditorState(
      holes: List.unmodifiable(holes),
      analysis: analysis,
      selectedHoleId: selectedHoleId,
      addMode: addMode ?? _stateOrDefaultAddMode,
      dirty: dirty,
    );
  }

  bool get _stateOrDefaultAddMode {
    try {
      return _state.addMode;
    } catch (_) {
      return false;
    }
  }

  void setAddMode(bool enabled) {
    _state = HitlEditorState(
      holes: _state.holes,
      analysis: _state.analysis,
      selectedHoleId: enabled ? null : _state.selectedHoleId,
      addMode: enabled,
      dirty: _state.dirty,
    );
  }

  void selectHole(String? id) {
    _state = HitlEditorState(
      holes: _state.holes,
      analysis: _state.analysis,
      selectedHoleId: id,
      addMode: false,
      dirty: _state.dirty,
    );
  }

  /// Thêm lỗ đạn mới tại toạ độ [centerMm] (gắn nguồn `MANUAL`).
  BulletHole addHole(Point2D centerMm) {
    final hole = BulletHole(
      id: 'manual_${DateTime.now().microsecondsSinceEpoch}_${_manualSeq++}',
      center: _clampToSheet(centerMm),
      confidence: 1.0,
      source: HoleSource.manual,
    );
    final next = [..._state.holes, hole];
    _state = _rebuild(
      next,
      selectedHoleId: hole.id,
      addMode: false,
      dirty: true,
    );
    return hole;
  }

  /// Di chuyển tâm lỗ đạn [id] tới [newCenterMm] và tính lại toàn bộ điểm/MPI.
  void moveHole(String id, Point2D newCenterMm) {
    final clamped = _clampToSheet(newCenterMm);
    final next = [
      for (final h in _state.holes)
        if (h.id == id)
          h.copyWith(
            center: clamped,
            source: HoleSource.manual,
            confidence: 1.0,
            flags: {...h.flags}
              ..remove(HoleFlag.suspectedOverlap)
              ..remove(HoleFlag.nearPreviousHole),
          )
        else
          h,
    ];
    _state = _rebuild(next, selectedHoleId: id, dirty: true);
  }

  /// Dịch tinh lỗ đang chọn thêm `(dxMm, dyMm)`.
  void nudgeSelected(double dxMm, double dyMm) {
    final sel = _state.selectedHole;
    if (sel == null) return;
    moveHole(sel.id, Point2D(sel.xMm + dxMm, sel.yMm + dyMm));
  }

  /// Xoá lỗ đạn [id] (lỗ nhận nhầm).
  void deleteHole(String id) {
    final next = _state.holes.where((h) => h.id != id).toList();
    final nextSel = _state.selectedHoleId == id ? null : _state.selectedHoleId;
    _state = _rebuild(next, selectedHoleId: nextSel, dirty: true);
  }

  /// Tách một lỗ (thường bị gắn cờ `SUSPECTED_OVERLAP`) thành 2 lỗ riêng biệt.
  ///
  /// Tự động dùng đúng hướng trục vết rách (`orig.axisAngleRad`) và khoảng cách
  /// đỉnh (`orig.axisLengthMm`) do CV đo được nếu người gọi không chỉ định góc.
  void splitHoleIntoTwo(String id, {double? angleRad}) {
    final idx = _state.holes.indexWhere((h) => h.id == id);
    if (idx < 0) return;
    final orig = _state.holes[idx];
    final effectiveAngle = angleRad ?? orig.axisAngleRad ?? 0.0;
    final defaultHalf = math.max(1.5, caliberMm * 0.38);
    final halfSep = orig.axisLengthMm != null
        ? (orig.axisLengthMm! * 0.5).clamp(caliberMm * 0.25, caliberMm * 0.55)
        : defaultHalf;
    final dx = halfSep * math.cos(effectiveAngle);
    final dy = halfSep * math.sin(effectiveAngle);

    final stamp = DateTime.now().microsecondsSinceEpoch;
    final h1 = BulletHole(
      id: 'split_${stamp}_${_manualSeq++}',
      center: _clampToSheet(Point2D(orig.xMm - dx, orig.yMm - dy)),
      confidence: 1.0,
      source: HoleSource.manual,
    );
    final h2 = BulletHole(
      id: 'split_${stamp}_${_manualSeq++}',
      center: _clampToSheet(Point2D(orig.xMm + dx, orig.yMm + dy)),
      confidence: 1.0,
      source: HoleSource.manual,
    );

    final next = [..._state.holes]
      ..removeAt(idx)
      ..insertAll(idx, [h1, h2]);
    _state = _rebuild(next, selectedHoleId: h1.id, dirty: true);
  }

  Point2D _clampToSheet(Point2D p) {
    final minX = -template.widthMm / 2 - template.originOffsetMm.x;
    final maxX = template.widthMm / 2 - template.originOffsetMm.x;
    final minY = -template.heightMm / 2 - template.originOffsetMm.y;
    final maxY = template.heightMm / 2 - template.originOffsetMm.y;
    return Point2D(
      p.x.clamp(minX, maxX),
      p.y.clamp(minY, maxY),
    );
  }
}
