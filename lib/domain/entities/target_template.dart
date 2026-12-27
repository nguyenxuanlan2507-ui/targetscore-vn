import '../../core/geometry/point2d.dart';
import 'enums.dart';
import 'score_zone.dart';

/// Cấu hình mã ArUco tuỳ chọn gắn ở 4 góc bảng bia để nắn phẳng chính xác.
///
/// Thứ tự [markerIds]: góc trên-trái, trên-phải, dưới-phải, dưới-trái
/// (nhìn thẳng vào bia).
class ArucoConfig {
  const ArucoConfig({
    this.enabled = false,
    this.dictionary = 'DICT_4X4_50',
    this.markerIds = const [0, 1, 2, 3],
    this.markerSizeMm = 30,
    this.marginMm = 10,
  });

  final bool enabled;
  final String dictionary;
  final List<int> markerIds;

  /// Cạnh của mã ArUco in ra (mm).
  final double markerSizeMm;

  /// Khoảng cách từ mép ngoài tờ bia tới mép ngoài mã ArUco (mm).
  final double marginMm;
}

/// Định nghĩa một mẫu bia, nạp từ JSON.
///
/// Hệ toạ độ chấm điểm: gốc `(0, 0)` = điểm ngắm (tâm vòng 10 với bia tròn),
/// x sang phải, y hướng lên, đơn vị mm. [originOffsetMm] là vị trí của gốc đó
/// so với TÂM TỜ GIẤY (cùng quy ước trục), dùng khi nắn phẳng ảnh.
abstract class TargetTemplate {
  TargetTemplate({
    required this.id,
    required this.name,
    required this.description,
    required this.widthMm,
    required this.heightMm,
    this.originOffsetMm = Point2D.origin,
    this.requiresCalibration = false,
    this.calibrationNote,
    this.aruco = const ArucoConfig(),
  });

  final String id;
  final String name;
  final String description;

  /// Kích thước tờ bia thực tế (mm) — cơ sở tính `px_per_mm` khi nắn phẳng.
  final double widthMm;
  final double heightMm;
  final Point2D originOffsetMm;

  /// `true` nếu số đo chỉ là mẫu tham khảo, người dùng phải tự đo & hiệu chuẩn.
  final bool requiresCalibration;
  final String? calibrationNote;
  final ArucoConfig aruco;

  TargetKind get kind;

  /// Các vùng điểm, sắp xếp GIẢM DẦN theo điểm.
  List<ScoreZone> get zones;

  /// Vùng tâm phụ (X / 10*) nếu có.
  ScoreZone? get innerTenZone;

  int get maxScore => zones.isEmpty ? 0 : zones.first.score;
}

/// Một vòng điểm: vòng [score] có bán kính [radiusMm].
class RingSpec {
  const RingSpec({required this.score, required this.radiusMm});

  final int score;
  final double radiusMm;
}

/// Bia vòng tròn đồng tâm (vòng 1–10 và tuỳ chọn tâm phụ X).
class ConcentricTemplate extends TargetTemplate {
  ConcentricTemplate({
    required super.id,
    required super.name,
    required super.description,
    required super.widthMm,
    required super.heightMm,
    required List<RingSpec> rings,
    this.innerTenRadiusMm,
    super.originOffsetMm,
    super.requiresCalibration,
    super.calibrationNote,
    super.aruco,
  })  : rings = List.unmodifiable(
          [...rings]..sort((a, b) => b.score.compareTo(a.score)),
        ),
        _zones = List.unmodifiable([
          for (final ring in ([...rings]
            ..sort((a, b) => b.score.compareTo(a.score))))
            CircleZone(
              score: ring.score,
              label: '${ring.score}',
              radiusMm: ring.radiusMm,
            ),
        ]);

  /// Các vòng, sắp xếp từ điểm cao (vòng trong) xuống thấp (vòng ngoài).
  final List<RingSpec> rings;

  /// Bán kính vòng tâm phụ X/10* (mm). `null` nếu bia không có.
  final double? innerTenRadiusMm;

  final List<ScoreZone> _zones;

  @override
  TargetKind get kind => TargetKind.concentric;

  @override
  List<ScoreZone> get zones => _zones;

  @override
  ScoreZone? get innerTenZone => innerTenRadiusMm == null
      ? null
      : CircleZone(score: maxScore, label: 'X', radiusMm: innerTenRadiusMm!);
}

/// Bia vùng điểm đa giác (hình người / ngực...) do người dùng tự nhập số đo.
class PolygonTemplate extends TargetTemplate {
  PolygonTemplate({
    required super.id,
    required super.name,
    required super.description,
    required super.widthMm,
    required super.heightMm,
    required List<PolygonZone> zones,
    super.originOffsetMm,
    super.requiresCalibration,
    super.calibrationNote,
    super.aruco,
  }) : _zones = List.unmodifiable(
          [...zones]..sort((a, b) => b.score.compareTo(a.score)),
        );

  final List<ScoreZone> _zones;

  @override
  TargetKind get kind => TargetKind.polygon;

  @override
  List<ScoreZone> get zones => _zones;

  @override
  ScoreZone? get innerTenZone => null;
}
