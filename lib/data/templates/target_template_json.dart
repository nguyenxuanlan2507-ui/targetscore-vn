import 'dart:convert';
import 'dart:math' as math;

import '../../core/error/app_failure.dart';
import '../../core/geometry/point2d.dart';
import '../../core/geometry/polygon_math.dart';
import '../../domain/entities/score_zone.dart';
import '../../domain/entities/target_template.dart';

/// Đọc / ghi mẫu bia từ JSON (schema version 1).
///
/// Mọi lỗi định dạng ném [TemplateFormatException] với thông điệp tiếng Việt
/// chỉ rõ trường sai, để người dùng tự sửa file JSON.
class TargetTemplateJson {
  const TargetTemplateJson._();

  static const int supportedSchemaVersion = 1;

  static TargetTemplate parse(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (e) {
      throw TemplateFormatException(
        'File mẫu bia không phải JSON hợp lệ: ${e.message}',
        cause: e,
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw const TemplateFormatException(
        'File mẫu bia phải là một đối tượng JSON.',
      );
    }
    return fromMap(decoded);
  }

  static TargetTemplate fromMap(Map<String, dynamic> map) {
    final version = _optInt(map, 'schema_version') ?? 1;
    if (version > supportedSchemaVersion) {
      throw TemplateFormatException(
        'Phiên bản schema mẫu bia ($version) mới hơn phiên bản ứng dụng hỗ trợ '
        '($supportedSchemaVersion). Hãy cập nhật ứng dụng.',
      );
    }

    final id = _reqString(map, 'id');
    final name = _reqString(map, 'name');
    final description = _optString(map, 'description') ?? '';
    final typeValue = _reqString(map, 'type');
    final widthMm = _reqPositive(map, 'width_mm');
    final heightMm = _reqPositive(map, 'height_mm');
    final requiresCalibration = _optBool(map, 'requires_calibration') ?? false;
    final calibrationNote = _optString(map, 'calibration_note');
    if (requiresCalibration && (calibrationNote == null || calibrationNote.isEmpty)) {
      throw const TemplateFormatException(
        'Mẫu có "requires_calibration": true phải có "calibration_note".',
      );
    }
    final originOffset = _parseOrigin(map['origin_offset_mm']);
    final aruco = _parseAruco(map['aruco']);

    switch (typeValue) {
      case 'CONCENTRIC':
        return _parseConcentric(
          map,
          id: id,
          name: name,
          description: description,
          widthMm: widthMm,
          heightMm: heightMm,
          originOffset: originOffset,
          requiresCalibration: requiresCalibration,
          calibrationNote: calibrationNote,
          aruco: aruco,
        );
      case 'POLYGON':
        return _parsePolygon(
          map,
          id: id,
          name: name,
          description: description,
          widthMm: widthMm,
          heightMm: heightMm,
          originOffset: originOffset,
          requiresCalibration: requiresCalibration,
          calibrationNote: calibrationNote,
          aruco: aruco,
        );
      default:
        throw TemplateFormatException(
          'Loại bia "$typeValue" không được hỗ trợ (chỉ CONCENTRIC hoặc POLYGON).',
        );
    }
  }

  static ConcentricTemplate _parseConcentric(
    Map<String, dynamic> map, {
    required String id,
    required String name,
    required String description,
    required double widthMm,
    required double heightMm,
    required Point2D originOffset,
    required bool requiresCalibration,
    required String? calibrationNote,
    required ArucoConfig aruco,
  }) {
    final rawRings = map['rings'];
    if (rawRings is! List || rawRings.isEmpty) {
      throw const TemplateFormatException(
        'Bia vòng tròn cần danh sách "rings" không rỗng.',
      );
    }
    final rings = <RingSpec>[];
    for (var i = 0; i < rawRings.length; i++) {
      final item = rawRings[i];
      if (item is! Map<String, dynamic>) {
        throw TemplateFormatException('rings[$i] phải là đối tượng JSON.');
      }
      rings.add(RingSpec(
        score: _reqInt(item, 'score', path: 'rings[$i]'),
        radiusMm: _reqPositive(item, 'radius_mm', path: 'rings[$i]'),
      ));
    }

    final sorted = [...rings]..sort((a, b) => b.score.compareTo(a.score));
    for (var i = 0; i < sorted.length; i++) {
      if (sorted[i].score <= 0) {
        throw TemplateFormatException(
          'Điểm vòng phải lớn hơn 0 (gặp ${sorted[i].score}).',
        );
      }
      if (i > 0) {
        if (sorted[i].score == sorted[i - 1].score) {
          throw TemplateFormatException(
            'Điểm vòng bị trùng: ${sorted[i].score}.',
          );
        }
        if (sorted[i].radiusMm <= sorted[i - 1].radiusMm) {
          throw TemplateFormatException(
            'Bán kính vòng ${sorted[i].score} (${sorted[i].radiusMm} mm) phải '
            'LỚN HƠN bán kính vòng ${sorted[i - 1].score} '
            '(${sorted[i - 1].radiusMm} mm).',
          );
        }
      }
    }

    final innerTen = _optPositive(map, 'inner_ten_radius_mm');
    if (innerTen != null && innerTen >= sorted.first.radiusMm) {
      throw TemplateFormatException(
        'Bán kính tâm phụ X ($innerTen mm) phải nhỏ hơn bán kính vòng '
        '${sorted.first.score} (${sorted.first.radiusMm} mm).',
      );
    }

    // Cho phép vòng ngoài cùng mở rộng tới nửa đường chéo tờ bia (vd vòng 5
    // trên Bia số 4 thực tế nằm ở hai góc dưới của khung 500×500 mm).
    final outerRadius = sorted.last.radiusMm;
    final halfDiag = math.sqrt(
      (widthMm / 2) * (widthMm / 2) + (heightMm / 2) * (heightMm / 2),
    );
    if (outerRadius > halfDiag + originOffset.norm) {
      throw TemplateFormatException(
        'Vòng ngoài cùng (bán kính $outerRadius mm) vượt quá kích thước tờ bia '
        '(${widthMm}x$heightMm mm).',
      );
    }

    return ConcentricTemplate(
      id: id,
      name: name,
      description: description,
      widthMm: widthMm,
      heightMm: heightMm,
      rings: rings,
      innerTenRadiusMm: innerTen,
      originOffsetMm: originOffset,
      requiresCalibration: requiresCalibration,
      calibrationNote: calibrationNote,
      aruco: aruco,
    );
  }

  static PolygonTemplate _parsePolygon(
    Map<String, dynamic> map, {
    required String id,
    required String name,
    required String description,
    required double widthMm,
    required double heightMm,
    required Point2D originOffset,
    required bool requiresCalibration,
    required String? calibrationNote,
    required ArucoConfig aruco,
  }) {
    final rawZones = map['zones'];
    if (rawZones is! List || rawZones.isEmpty) {
      throw const TemplateFormatException(
        'Bia đa giác cần danh sách "zones" không rỗng.',
      );
    }
    final zones = <PolygonZone>[];
    final seenScores = <int>{};
    for (var i = 0; i < rawZones.length; i++) {
      final item = rawZones[i];
      final path = 'zones[$i]';
      if (item is! Map<String, dynamic>) {
        throw TemplateFormatException('$path phải là đối tượng JSON.');
      }
      final score = _reqInt(item, 'score', path: path);
      if (score <= 0) {
        throw TemplateFormatException('$path: điểm vùng phải lớn hơn 0.');
      }
      if (!seenScores.add(score)) {
        throw TemplateFormatException('$path: điểm vùng $score bị trùng.');
      }
      final label = _optString(item, 'label') ?? '$score';
      final rawPoly = item['polygon_mm'];
      if (rawPoly is! List || rawPoly.length < 3) {
        throw TemplateFormatException(
          '$path: "polygon_mm" cần tối thiểu 3 đỉnh.',
        );
      }
      final vertices = <Point2D>[];
      for (var k = 0; k < rawPoly.length; k++) {
        final v = rawPoly[k];
        if (v is! List ||
            v.length != 2 ||
            v[0] is! num ||
            v[1] is! num ||
            !(v[0] as num).toDouble().isFinite ||
            !(v[1] as num).toDouble().isFinite) {
          throw TemplateFormatException(
            '$path.polygon_mm[$k] phải có dạng [x, y] với x, y là số.',
          );
        }
        vertices.add(Point2D((v[0] as num).toDouble(), (v[1] as num).toDouble()));
      }
      if (PolygonMath.area(vertices) < 1e-6) {
        throw TemplateFormatException('$path: đa giác có diện tích bằng 0.');
      }
      zones.add(PolygonZone(label: label, score: score, vertices: vertices));
    }

    return PolygonTemplate(
      id: id,
      name: name,
      description: description,
      widthMm: widthMm,
      heightMm: heightMm,
      zones: zones,
      originOffsetMm: originOffset,
      requiresCalibration: requiresCalibration,
      calibrationNote: calibrationNote,
      aruco: aruco,
    );
  }

  // ---------------------------------------------------------------- toJson

  static String encode(TargetTemplate template) =>
      const JsonEncoder.withIndent('  ').convert(toMap(template));

  static Map<String, dynamic> toMap(TargetTemplate t) {
    final map = <String, dynamic>{
      'schema_version': supportedSchemaVersion,
      'id': t.id,
      'type': t.kind.jsonValue,
      'name': t.name,
      'description': t.description,
      'requires_calibration': t.requiresCalibration,
      'calibration_note': t.calibrationNote,
      'width_mm': t.widthMm,
      'height_mm': t.heightMm,
      'origin_offset_mm': {'x': t.originOffsetMm.x, 'y': t.originOffsetMm.y},
      'aruco': {
        'enabled': t.aruco.enabled,
        'dictionary': t.aruco.dictionary,
        'marker_ids': t.aruco.markerIds,
        'marker_size_mm': t.aruco.markerSizeMm,
        'margin_mm': t.aruco.marginMm,
      },
    };
    if (t is ConcentricTemplate) {
      map['rings'] = [
        for (final r in t.rings) {'score': r.score, 'radius_mm': r.radiusMm},
      ];
      map['inner_ten_radius_mm'] = t.innerTenRadiusMm;
    } else if (t is PolygonTemplate) {
      map['zones'] = [
        for (final z in t.zones.cast<PolygonZone>())
          {
            'label': z.label,
            'score': z.score,
            'polygon_mm': [
              for (final v in z.vertices) [v.x, v.y],
            ],
          },
      ];
    }
    return map;
  }

  // --------------------------------------------------------------- helpers

  static Point2D _parseOrigin(Object? raw) {
    if (raw == null) return Point2D.origin;
    if (raw is! Map<String, dynamic>) {
      throw const TemplateFormatException(
        '"origin_offset_mm" phải là đối tượng {"x": .., "y": ..}.',
      );
    }
    final x = raw['x'];
    final y = raw['y'];
    if (x is! num || y is! num) {
      throw const TemplateFormatException(
        '"origin_offset_mm" cần có x, y là số.',
      );
    }
    return Point2D(x.toDouble(), y.toDouble());
  }

  static ArucoConfig _parseAruco(Object? raw) {
    if (raw == null) return const ArucoConfig();
    if (raw is! Map<String, dynamic>) {
      throw const TemplateFormatException('"aruco" phải là đối tượng JSON.');
    }
    final idsRaw = raw['marker_ids'];
    List<int> ids = const [0, 1, 2, 3];
    if (idsRaw != null) {
      if (idsRaw is! List || idsRaw.length != 4 || idsRaw.any((e) => e is! int)) {
        throw const TemplateFormatException(
          '"aruco.marker_ids" phải gồm đúng 4 số nguyên (4 góc bia).',
        );
      }
      ids = idsRaw.cast<int>();
      if (ids.toSet().length != 4) {
        throw const TemplateFormatException(
          '"aruco.marker_ids" không được trùng nhau.',
        );
      }
    }
    return ArucoConfig(
      enabled: _optBool(raw, 'enabled', path: 'aruco') ?? false,
      dictionary: _optString(raw, 'dictionary', path: 'aruco') ?? 'DICT_4X4_50',
      markerIds: ids,
      markerSizeMm: _optPositive(raw, 'marker_size_mm', path: 'aruco') ?? 30.0,
      marginMm: _optPositive(raw, 'margin_mm', path: 'aruco') ?? 10.0,
    );
  }

  static String _p(String? path, String key) =>
      path == null ? '"$key"' : '"$path.$key"';

  static String _reqString(Map<String, dynamic> m, String key, {String? path}) {
    final v = m[key];
    if (v is! String || v.trim().isEmpty) {
      throw TemplateFormatException(
        'Thiếu hoặc sai trường chuỗi ${_p(path, key)}.',
      );
    }
    return v;
  }

  static String? _optString(Map<String, dynamic> m, String key, {String? path}) {
    final v = m[key];
    if (v == null) return null;
    if (v is! String) {
      throw TemplateFormatException('Trường ${_p(path, key)} phải là chuỗi.');
    }
    return v;
  }

  static bool? _optBool(Map<String, dynamic> m, String key, {String? path}) {
    final v = m[key];
    if (v == null) return null;
    if (v is! bool) {
      throw TemplateFormatException('Trường ${_p(path, key)} phải là true/false.');
    }
    return v;
  }

  static int? _optInt(Map<String, dynamic> m, String key) {
    final v = m[key];
    if (v == null) return null;
    if (v is! int) {
      throw TemplateFormatException('Trường "$key" phải là số nguyên.');
    }
    return v;
  }

  static int _reqInt(Map<String, dynamic> m, String key, {String? path}) {
    final v = m[key];
    if (v is! int) {
      throw TemplateFormatException(
        'Thiếu hoặc sai trường số nguyên ${_p(path, key)}.',
      );
    }
    return v;
  }

  static double _reqPositive(Map<String, dynamic> m, String key, {String? path}) {
    final v = m[key];
    if (v is! num || !v.toDouble().isFinite || v <= 0) {
      throw TemplateFormatException(
        'Trường ${_p(path, key)} phải là số dương.',
      );
    }
    return v.toDouble();
  }

  static double? _optPositive(Map<String, dynamic> m, String key, {String? path}) {
    final v = m[key];
    if (v == null) return null;
    if (v is! num || !v.toDouble().isFinite || v <= 0) {
      throw TemplateFormatException(
        'Trường ${_p(path, key)} phải là số dương (hoặc bỏ trống).',
      );
    }
    return v.toDouble();
  }
}
