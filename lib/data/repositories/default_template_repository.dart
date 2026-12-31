import '../../core/error/app_failure.dart';
import '../../domain/entities/target_template.dart';
import '../../domain/repositories/repositories.dart';
import '../db/app_database.dart';
import '../templates/target_template_json.dart';

/// Hàm đọc file text từ assets (inject để dễ test; production dùng rootBundle).
typedef AssetTextLoader = Future<String> Function(String path);

/// Nạp mẫu bia dựng sẵn (assets) và mẫu tuỳ chỉnh (SQLite).
class DefaultTemplateRepository implements TemplateRepository {
  DefaultTemplateRepository({
    required AppDatabase database,
    required this.loadAsset,
    this.builtInAssetPaths = defaultBuiltInAssets,
  }) : _db = database;

  static const List<String> defaultBuiltInAssets = [
    'assets/templates/bia_so_4_reference.json',
    'assets/templates/bia_cham_reference.json',
    'assets/templates/concentric_default.json',
    'assets/templates/polygon_reference.json',
  ];

  final AppDatabase _db;
  final AssetTextLoader loadAsset;
  final List<String> builtInAssetPaths;

  Future<List<TargetTemplate>> _loadBuiltIn() async {
    final result = <TargetTemplate>[];
    for (final path in builtInAssetPaths) {
      try {
        result.add(TargetTemplateJson.parse(await loadAsset(path)));
      } on TemplateFormatException catch (e) {
        throw TemplateFormatException('$path: ${e.message}', cause: e);
      }
    }
    return result;
  }

  @override
  Future<List<TargetTemplate>> loadAll() async {
    final builtIn = await _loadBuiltIn();
    final rows = await _db.select(_db.customTemplates).get();
    final custom = <TargetTemplate>[];
    for (final row in rows) {
      try {
        custom.add(TargetTemplateJson.parse(row.json));
      } on TemplateFormatException {
        // Mẫu tuỳ chỉnh bị hỏng không được làm sập danh sách; bỏ qua mẫu đó.
        continue;
      }
    }
    return [...builtIn, ...custom];
  }

  @override
  Future<TargetTemplate?> findById(String id) async {
    for (final t in await loadAll()) {
      if (t.id == id) return t;
    }
    return null;
  }

  @override
  Future<TargetTemplate> saveCustomFromJson(String json) async {
    final template = TargetTemplateJson.parse(json);
    final builtIn = await _loadBuiltIn();
    if (builtIn.any((t) => t.id == template.id)) {
      throw TemplateFormatException(
        'Mã mẫu "${template.id}" trùng với mẫu dựng sẵn. Hãy đổi "id".',
      );
    }
    await _db.into(_db.customTemplates).insertOnConflictUpdate(
          CustomTemplatesCompanion.insert(
            id: template.id,
            json: TargetTemplateJson.encode(template),
          ),
        );
    return template;
  }

  @override
  Future<void> deleteCustom(String id) async {
    await (_db.delete(_db.customTemplates)..where((t) => t.id.equals(id))).go();
  }
}
