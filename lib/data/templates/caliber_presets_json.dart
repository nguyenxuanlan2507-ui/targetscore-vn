import 'dart:convert';

import '../../core/error/app_failure.dart';
import '../../domain/entities/caliber_preset.dart';

/// Đọc danh sách cỡ đạn có sẵn từ `assets/presets/calibers.json`.
class CaliberPresetsJson {
  const CaliberPresetsJson._();

  static List<CaliberPreset> parse(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (e) {
      throw TemplateFormatException(
        'File cỡ đạn không phải JSON hợp lệ: ${e.message}',
        cause: e,
      );
    }
    final list = decoded is Map<String, dynamic> ? decoded['calibers'] : null;
    if (list is! List || list.isEmpty) {
      throw const TemplateFormatException(
        'File cỡ đạn cần có danh sách "calibers" không rỗng.',
      );
    }
    final presets = <CaliberPreset>[];
    final ids = <String>{};
    for (var i = 0; i < list.length; i++) {
      final item = list[i];
      if (item is! Map<String, dynamic>) {
        throw TemplateFormatException('calibers[$i] phải là đối tượng JSON.');
      }
      final id = item['id'];
      final name = item['name'];
      final diameter = item['diameter_mm'];
      if (id is! String || id.isEmpty || name is! String || name.isEmpty) {
        throw TemplateFormatException('calibers[$i] thiếu "id" hoặc "name".');
      }
      if (diameter is! num || !diameter.toDouble().isFinite || diameter <= 0) {
        throw TemplateFormatException(
          'calibers[$i].diameter_mm phải là số dương.',
        );
      }
      if (!ids.add(id)) {
        throw TemplateFormatException('Mã cỡ đạn bị trùng: $id.');
      }
      presets.add(CaliberPreset(
        id: id,
        name: name,
        diameterMm: diameter.toDouble(),
      ));
    }
    return presets;
  }
}
