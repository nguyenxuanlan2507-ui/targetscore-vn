import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../vision/image_quality_checker.dart';
import '../vision/pipeline_models.dart';

/// Cài đặt cục bộ của ứng dụng (lưu offline dạng JSON).
class AppSettings {
  const AppSettings({
    this.detectorKind = DetectorKind.cv,
    this.tfliteModelPath,
    this.minLaplacianVariance = 80.0,
    this.maxHighlightRatio = 0.15,
    this.maxShadowRatio = 0.25,
    this.boundaryToleranceMm = 0.5,
  });

  final DetectorKind detectorKind;
  final String? tfliteModelPath;
  final double minLaplacianVariance;
  final double maxHighlightRatio;
  final double maxShadowRatio;
  final double boundaryToleranceMm;

  ImageQualityThresholds get qualityThresholds => ImageQualityThresholds(
        minLaplacianVariance: minLaplacianVariance,
        maxHighlightRatio: maxHighlightRatio,
        maxShadowRatio: maxShadowRatio,
      );

  DetectorConfig get detectorConfig => DetectorConfig(
        kind: detectorKind,
        modelPath: tfliteModelPath,
      );

  AppSettings copyWith({
    DetectorKind? detectorKind,
    String? tfliteModelPath,
    bool clearModelPath = false,
    double? minLaplacianVariance,
    double? maxHighlightRatio,
    double? maxShadowRatio,
    double? boundaryToleranceMm,
  }) {
    return AppSettings(
      detectorKind: detectorKind ?? this.detectorKind,
      tfliteModelPath:
          clearModelPath ? null : (tfliteModelPath ?? this.tfliteModelPath),
      minLaplacianVariance: minLaplacianVariance ?? this.minLaplacianVariance,
      maxHighlightRatio: maxHighlightRatio ?? this.maxHighlightRatio,
      maxShadowRatio: maxShadowRatio ?? this.maxShadowRatio,
      boundaryToleranceMm: boundaryToleranceMm ?? this.boundaryToleranceMm,
    );
  }

  Map<String, dynamic> toJson() => {
        'detector_kind': detectorKind.name,
        'tflite_model_path': tfliteModelPath,
        'min_laplacian_variance': minLaplacianVariance,
        'max_highlight_ratio': maxHighlightRatio,
        'max_shadow_ratio': maxShadowRatio,
        'boundary_tolerance_mm': boundaryToleranceMm,
      };

  factory AppSettings.fromJson(Map<String, dynamic> map) {
    final kindStr = map['detector_kind'] as String?;
    final kind = DetectorKind.values.firstWhere(
      (k) => k.name == kindStr,
      orElse: () => DetectorKind.cv,
    );
    return AppSettings(
      detectorKind: kind,
      tfliteModelPath: map['tflite_model_path'] as String?,
      minLaplacianVariance:
          (map['min_laplacian_variance'] as num?)?.toDouble() ?? 80.0,
      maxHighlightRatio:
          (map['max_highlight_ratio'] as num?)?.toDouble() ?? 0.15,
      maxShadowRatio: (map['max_shadow_ratio'] as num?)?.toDouble() ?? 0.25,
      boundaryToleranceMm:
          (map['boundary_tolerance_mm'] as num?)?.toDouble() ?? 0.5,
    );
  }
}

class AppSettingsStorage {
  AppSettingsStorage({Future<Directory> Function()? rootDirectoryProvider})
      : _rootDirectoryProvider =
            rootDirectoryProvider ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _rootDirectoryProvider;

  Future<File> _file() async {
    final dir = await _rootDirectoryProvider();
    return File('${dir.path}${Platform.pathSeparator}targetscore_settings.json');
  }

  Future<AppSettings> load() async {
    try {
      final f = await _file();
      if (!f.existsSync()) return const AppSettings();
      final raw = jsonDecode(await f.readAsString());
      if (raw is Map<String, dynamic>) {
        return AppSettings.fromJson(raw);
      }
      return const AppSettings();
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> save(AppSettings settings) async {
    final f = await _file();
    await f.writeAsString(jsonEncode(settings.toJson()), flush: true);
  }
}
