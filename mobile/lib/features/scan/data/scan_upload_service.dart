import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/cloudinary_service.dart';

/// Upload foto scan ke Cloudinary. Gagal → `null`, insert tetap jalan tanpa
/// gambar (F8 menampilkan placeholder).
class ScanUploadService {
  ScanUploadService(this._cloudinary);

  final CloudinaryService _cloudinary;

  Future<String?> upload(String localPath) =>
      _cloudinary.uploadImage(File(localPath));
}

final scanUploadServiceProvider = Provider<ScanUploadService>((ref) {
  return ScanUploadService(ref.read(cloudinaryServiceProvider));
});
