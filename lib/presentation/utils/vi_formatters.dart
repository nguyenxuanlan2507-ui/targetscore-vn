import '../../domain/ballistics/impact_offset.dart';
import '../../domain/ballistics/sight_adjustment.dart';
import '../../domain/entities/enums.dart';
import '../../domain/scoring/round_analyzer.dart';

/// Định dạng văn bản tiếng Việt cho kết quả bắn.
class ViFormatters {
  const ViFormatters._();

  static String _cm(double mm) => (mm / 10).toStringAsFixed(1);

  /// Ví dụ: `Lệch Phải 3.2 cm, Cao 1.8 cm`.
  static String describeImpactOffset(ImpactOffset offset) {
    final parts = <String>[];
    final hCm = _cm(offset.horizontalAbsMm);
    final vCm = _cm(offset.verticalAbsMm);

    if (hCm != '0.0' && offset.horizontalDirection != HorizontalDirection.centered) {
      final dir = offset.horizontalDirection == HorizontalDirection.right
          ? 'Phải'
          : 'Trái';
      parts.add('Lệch $dir $hCm cm');
    }
    if (vCm != '0.0' && offset.verticalDirection != VerticalDirection.centered) {
      final dir =
          offset.verticalDirection == VerticalDirection.high ? 'Cao' : 'Thấp';
      parts.add(parts.isEmpty ? 'Lệch $dir $vCm cm' : '$dir $vCm cm');
    }
    return parts.isEmpty ? 'Đúng tâm' : parts.join(', ');
  }

  /// Gợi ý chỉnh thước ngắm, ví dụ: `Chỉnh Trái 3.2 click, Xuống 1.8 click`.
  static String describeSightCorrection(SightCorrection c) {
    final parts = <String>[];
    final wStr = c.windageClicks.toStringAsFixed(1);
    final eStr = c.elevationClicks.toStringAsFixed(1);
    if (wStr != '0.0' && c.windageDirection != HorizontalDirection.centered) {
      final dir =
          c.windageDirection == HorizontalDirection.left ? 'Trái' : 'Phải';
      parts.add('$dir $wStr click');
    }
    if (eStr != '0.0' && c.elevationDirection != VerticalDirection.centered) {
      final dir = c.elevationDirection == VerticalDirection.high ? 'Lên' : 'Xuống';
      parts.add('$dir $eStr click');
    }
    final body = parts.isEmpty ? 'Không cần chỉnh' : 'Chỉnh ${parts.join(', ')}';
    return '$body (${SightCorrection.disclaimerVi})';
  }

  /// Thông báo đối chiếu số viên khai báo với số lỗ phát hiện.
  static String describeShotCountCheck(ShotCountCheck check) {
    switch (check.status) {
      case ShotCountStatus.match:
        return 'Khớp số viên: ${check.detected}/${check.declared}.';
      case ShotCountStatus.missing:
        return 'Thiếu ${-check.difference} lỗ (${check.detected}/${check.declared}): '
            'nghi trượt bia hoặc chồng lỗ.';
      case ShotCountStatus.extra:
        return 'Dư ${check.difference} lỗ (${check.detected}/${check.declared}): '
            'nghi bóng đổ, vết rách cũ hoặc vật thể lạ.';
    }
  }
}
