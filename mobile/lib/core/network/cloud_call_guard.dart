import 'dart:async';

import '../errors/app_failure.dart';

/// Jalankan satu panggilan cloud dengan timeout + pemetaan error seragam.
///
/// Satu-satunya tempat yang memutuskan kapan sesi dibuang:
/// - [SessionExpiredFailure] → panggil [onSessionExpired] (signOut lokal),
///   supaya auth gate mengarahkan user ke halaman login.
/// - [NetworkFailure] → **tidak** menyentuh sesi; user bisa coba lagi.
///
/// [sessionExpired] dievaluasi saat error terjadi (bukan saat panggilan
/// dimulai), karena status sesi bisa berubah selama request berjalan.
Future<T> guardCloudCall<T>({
  required Future<T> Function() call,
  required bool Function() sessionExpired,
  required Future<void> Function() onSessionExpired,
  Duration timeout = const Duration(seconds: 15),
}) async {
  try {
    return await call().timeout(timeout);
  } on TimeoutException catch (error) {
    throw NetworkFailure(cause: error);
  } catch (error) {
    final failure = mapCloudError(error, sessionExpired: sessionExpired());
    if (failure is SessionExpiredFailure) {
      try {
        await onSessionExpired();
      } catch (_) {
        // SignOut lokal gagal (mis. storage) — error asli tetap dilempar;
        // gate akan mengevaluasi ulang saat request berikutnya.
      }
    }
    throw failure;
  }
}
