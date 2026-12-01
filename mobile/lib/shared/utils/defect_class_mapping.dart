import '../enums/defect_class.dart';

/// Decode `analyses.detections[].d` — format milik kita, **lowercase**.
///
/// Nilai tak dikenal melempar: default ke `Normal` akan menyembunyikan
/// defect parah sebagai biji sehat.
DefectClass defectClassFromDetectionCode(String code) {
  return switch (code.toLowerCase()) {
    'normal' => DefectClass.normal,
    'quaker' => DefectClass.quaker,
    'broken' => DefectClass.broken,
    'severe' => DefectClass.severe,
    _ => throw FormatException('Kelas defect tidak dikenal: $code'),
  };
}

/// Encode ke `detections[].d` — lowercase.
String detectionCodeForDefect(DefectClass value) {
  return switch (value) {
    DefectClass.normal => 'normal',
    DefectClass.quaker => 'quaker',
    DefectClass.broken => 'broken',
    DefectClass.severe => 'severe',
  };
}

/// Encode ke `analysis_defects.defect_class` — **Title Case**, sesuai CHECK
/// cloud. Dua representasi ini tidak boleh tertukar.
String defectClassNameForCloud(DefectClass value) {
  return switch (value) {
    DefectClass.normal => 'Normal',
    DefectClass.quaker => 'Quaker',
    DefectClass.broken => 'Broken',
    DefectClass.severe => 'Severe',
  };
}

/// Decode kolom `analysis_defects.defect_class` (Title Case dari cloud).
DefectClass defectClassFromCloudName(String name) {
  return switch (name) {
    'Normal' => DefectClass.normal,
    'Quaker' => DefectClass.quaker,
    'Broken' => DefectClass.broken,
    'Severe' => DefectClass.severe,
    _ => throw FormatException('Kelas defect cloud tidak dikenal: $name'),
  };
}
