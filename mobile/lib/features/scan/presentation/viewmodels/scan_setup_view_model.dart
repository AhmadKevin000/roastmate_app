import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Nama jenis biji kopi yang diisi pengguna sebelum scan.
///
/// State lokal sesi: dipakai untuk menimpa `batchName` pada hasil analisis.
final scanBatchNameProvider = StateProvider<String>((ref) => '');

/// true → layar Detail Inspeksi membuka dialog nama batch otomatis sekali
/// (setelah scan sukses; dibaca lalu langsung di-reset).
final promptBatchNameProvider = StateProvider<bool>((ref) => false);
