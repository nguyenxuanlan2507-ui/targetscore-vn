import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:targetscore_vn/core/error/app_failure.dart';
import 'package:targetscore_vn/data/templates/caliber_presets_json.dart';
import 'package:targetscore_vn/data/templates/target_template_json.dart';
import 'package:targetscore_vn/domain/entities/enums.dart';
import 'package:targetscore_vn/domain/entities/target_template.dart';

String readAsset(String path) => File(path).readAsStringSync();

Map<String, dynamic> baseConcentric() =>
    jsonDecode(readAsset('assets/templates/concentric_default.json'))
        as Map<String, dynamic>;

Map<String, dynamic> basePolygon() =>
    jsonDecode(readAsset('assets/templates/polygon_reference.json'))
        as Map<String, dynamic>;

void expectInvalid(Map<String, dynamic> map, Pattern messagePart) {
  expect(
    () => TargetTemplateJson.parse(jsonEncode(map)),
    throwsA(
      isA<TemplateFormatException>()
          .having((e) => e.message, 'message', contains(messagePart)),
    ),
  );
}

void main() {
  group('Mẫu bia dựng sẵn', () {
    test('concentric_default.json: 10 vòng, tâm phụ X, không cần hiệu chuẩn', () {
      final t = TargetTemplateJson.parse(
          readAsset('assets/templates/concentric_default.json'));
      expect(t, isA<ConcentricTemplate>());
      t as ConcentricTemplate;
      expect(t.kind, TargetKind.concentric);
      expect(t.rings, hasLength(10));
      expect(t.rings.first.score, 10);
      expect(t.rings.first.radiusMm, 10);
      expect(t.rings.last.score, 1);
      expect(t.maxScore, 10);
      expect(t.innerTenRadiusMm, 5);
      expect(t.requiresCalibration, isFalse);
      expect(t.widthMm, 250);
    });

    test('polygon_reference.json: có nhãn cần hiệu chuẩn số đo thực', () {
      final t = TargetTemplateJson.parse(
          readAsset('assets/templates/polygon_reference.json'));
      expect(t, isA<PolygonTemplate>());
      expect(t.requiresCalibration, isTrue);
      expect(t.calibrationNote, 'Mẫu tham khảo - cần hiệu chuẩn số đo thực');
      expect(t.name, contains('Mẫu tham khảo - cần hiệu chuẩn số đo thực'));
      expect(t.zones, hasLength(3));
      expect(t.zones.first.score, 10);
      expect(t.originOffsetMm.y, 100);
    });

    test('calibers.json: đủ 6 cỡ đạn yêu cầu', () {
      final presets =
          CaliberPresetsJson.parse(readAsset('assets/presets/calibers.json'));
      expect(presets.map((p) => p.name),
          containsAll(['5.45 mm', '5.56 mm', '7.62 mm', '9 mm', '4.5 mm / .177', '.22 LR']));
      expect(presets.firstWhere((p) => p.id == '9_00').diameterMm, 9.0);
      expect(presets.firstWhere((p) => p.id == '4_5_177').radiusMm, 2.25);
    });
  });

  group('Round-trip JSON', () {
    test('bia tròn', () {
      final t = TargetTemplateJson.parse(
          readAsset('assets/templates/concentric_default.json'));
      final again = TargetTemplateJson.parse(TargetTemplateJson.encode(t));
      expect(TargetTemplateJson.toMap(again), TargetTemplateJson.toMap(t));
    });

    test('bia đa giác', () {
      final t = TargetTemplateJson.parse(
          readAsset('assets/templates/polygon_reference.json'));
      final again = TargetTemplateJson.parse(TargetTemplateJson.encode(t));
      expect(TargetTemplateJson.toMap(again), TargetTemplateJson.toMap(t));
    });
  });

  group('Kiểm tra lỗi định dạng', () {
    test('không phải JSON', () {
      expect(() => TargetTemplateJson.parse('{không hợp lệ'),
          throwsA(isA<TemplateFormatException>()));
    });

    test('không phải đối tượng JSON', () {
      expect(() => TargetTemplateJson.parse('[1,2]'),
          throwsA(isA<TemplateFormatException>()));
    });

    test('thiếu id', () {
      final m = baseConcentric()..remove('id');
      expectInvalid(m, '"id"');
    });

    test('loại bia không hỗ trợ', () {
      expectInvalid(baseConcentric()..['type'] = 'TRIANGLE', 'TRIANGLE');
    });

    test('schema_version mới hơn', () {
      expectInvalid(baseConcentric()..['schema_version'] = 99, 'schema');
    });

    test('kích thước tờ bia không dương', () {
      expectInvalid(baseConcentric()..['width_mm'] = 0, 'width_mm');
    });

    test('bán kính vòng không tăng dần ra ngoài', () {
      final m = baseConcentric();
      (m['rings'] as List)[1] = {'score': 9, 'radius_mm': 8.0}; // < vòng 10
      expectInvalid(m, 'LỚN HƠN');
    });

    test('điểm vòng trùng nhau', () {
      final m = baseConcentric();
      (m['rings'] as List)[1] = {'score': 10, 'radius_mm': 20.0};
      expectInvalid(m, 'trùng');
    });

    test('tâm phụ X lớn hơn vòng 10', () {
      expectInvalid(baseConcentric()..['inner_ten_radius_mm'] = 12.0, 'tâm phụ');
    });

    test('vòng ngoài vượt tờ bia', () {
      final m = baseConcentric()
        ..['width_mm'] = 100.0
        ..['height_mm'] = 100.0;
      expectInvalid(m, 'vượt quá');
    });

    test('rings rỗng', () {
      expectInvalid(baseConcentric()..['rings'] = [], 'rings');
    });

    test('polygon ít hơn 3 đỉnh', () {
      final m = basePolygon();
      (m['zones'] as List)[0]['polygon_mm'] = [
        [0, 0],
        [1, 1],
      ];
      expectInvalid(m, '3 đỉnh');
    });

    test('polygon có đỉnh sai dạng', () {
      final m = basePolygon();
      (m['zones'] as List)[0]['polygon_mm'] = [
        [0, 0],
        [1, 'a'],
        [2, 3],
      ];
      expectInvalid(m, '[x, y]');
    });

    test('polygon diện tích bằng 0 (3 điểm thẳng hàng)', () {
      final m = basePolygon();
      (m['zones'] as List)[0]['polygon_mm'] = [
        [0, 0],
        [1, 1],
        [2, 2],
      ];
      expectInvalid(m, 'diện tích');
    });

    test('hai vùng cùng điểm', () {
      final m = basePolygon();
      (m['zones'] as List)[1]['score'] = 10;
      expectInvalid(m, 'trùng');
    });

    test('requires_calibration thiếu ghi chú', () {
      final m = basePolygon()..['calibration_note'] = null;
      expectInvalid(m, 'calibration_note');
    });

    test('ArUco marker_ids sai số lượng', () {
      final m = baseConcentric();
      (m['aruco'] as Map)['marker_ids'] = [0, 1, 2];
      expectInvalid(m, 'marker_ids');
    });

    test('cỡ đạn trùng mã', () {
      expect(
        () => CaliberPresetsJson.parse(jsonEncode({
          'calibers': [
            {'id': 'a', 'name': 'A', 'diameter_mm': 5.0},
            {'id': 'a', 'name': 'B', 'diameter_mm': 6.0},
          ]
        })),
        throwsA(isA<TemplateFormatException>()),
      );
    });

    test('cỡ đạn đường kính âm', () {
      expect(
        () => CaliberPresetsJson.parse(jsonEncode({
          'calibers': [
            {'id': 'a', 'name': 'A', 'diameter_mm': -1},
          ]
        })),
        throwsA(isA<TemplateFormatException>()),
      );
    });
  });
}
