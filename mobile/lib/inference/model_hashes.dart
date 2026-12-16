/// Integritas artefak model: SHA-256 per file.
///
/// Cek ukuran saja tidak cukup — file ter-truncate dengan ukuran kebetulan
/// sama, atau model diganti tapi jumlah kelas berubah, menghasilkan prediksi
/// salah tanpa error. Hash diverifikasi sekali per proses saat copy asset.
///
/// Nilai di bawah adalah hash `assets/models/*.tflite` yang dipakai training
/// (`ml/`). Bump bersamaan saat model diganti.
library;

const Map<String, String> kModelSha256 = <String, String>{
  'bean_detection.tflite':
      '7d631c8c8e831bee8908e6e60579685828322e22d9747a6151fcba2482a26c3b',
  'species_classifier.tflite':
      'db4b6b393f8ed7d7559680db8520ef9b72fe2a1601be3a561be5cd419c089e8f',
  'roast_classifier.tflite':
      '474c4463377c4c622988741f4069301a1067413544292f6f21de7eb5320f4508',
  'defect_classifier.tflite':
      'b6d4ac8a302612bd357323050f1cf0f78f55a131d4b24c27b6441df79de9aad9',
};

/// Versi pipeline, diturunkan dari hash artefak (8 char pertama tiap model).
///
/// Dipakai di `analyses.model_version` supaya hasil bisa dilacak ke model.
String modelVersionFromHashes() {
  String short(String name) => kModelSha256[name]!.substring(0, 6);
  return 'ml-v3 (yolov8n-fp16@${short('bean_detection.tflite')} detector-only + '
      'mobilenetv3-fp32@${short('species_classifier.tflite')}/'
      '${short('roast_classifier.tflite')}/${short('defect_classifier.tflite')})';
}
