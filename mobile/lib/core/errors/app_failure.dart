/// Kegagalan lintas fitur yang sudah dipetakan ke pesan siap tampil.
///
/// Semua jalur cloud melempar turunan [AppFailure] supaya UI tidak pernah
/// menampilkan `AuthException`/`PostgrestException` mentah ke user.
library;

import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Kegagalan yang bisa dijelaskan ke user tanpa detail teknis.
sealed class AppFailure implements Exception {
  const AppFailure({this.cause});

  /// Error asli dari SDK — hanya untuk `debugPrint`, jangan ditampilkan.
  final Object? cause;
}

/// Sesi/token sudah tidak valid dan refresh gagal — perlu login ulang.
class SessionExpiredFailure extends AppFailure {
  const SessionExpiredFailure({super.cause});

  @override
  String toString() => 'SessionExpiredFailure';
}

/// Jaringan lambat/terputus atau server tidak terjangkau. **Bukan** sesi mati.
class NetworkFailure extends AppFailure {
  const NetworkFailure({super.cause});

  @override
  String toString() => 'NetworkFailure';
}

/// Kegagalan server lain (validasi, RLS, 5xx).
class ApiFailure extends AppFailure {
  const ApiFailure(this.message, {super.cause});

  final String message;

  @override
  String toString() => 'ApiFailure($message)';
}

/// Pesan siap tampil untuk semua jenis error.
String userMessage(Object error) {
  if (error is SessionExpiredFailure) {
    return 'Sesi kamu berakhir. Silakan masuk lagi.';
  }
  if (error is NetworkFailure) {
    return 'Koneksi lambat atau terputus. Coba lagi.';
  }
  return 'Terjadi kesalahan. Coba lagi.';
}

/// True bila error berarti sesi sudah tidak valid.
bool isSessionExpired(Object error) => error is SessionExpiredFailure;

/// Pemetaan error lapisan cloud → [AppFailure].
///
/// [sessionExpired] dihitung pemanggil (mis. `session.isExpired`) karena
/// exception Supabase tidak membawa status sesi. Error jaringan **tidak**
/// pernah dipetakan ke [SessionExpiredFailure] — sesi tidak dibuang saat
/// koneksi bermasalah.
AppFailure mapCloudError(Object error, {required bool sessionExpired}) {
  if (error is AppFailure) return error;
  if (error is TimeoutException) return NetworkFailure(cause: error);
  // AuthRetryableFetchException = tidak bisa menjangkau server (offline/DNS).
  if (error is AuthRetryableFetchException) return NetworkFailure(cause: error);
  if (error is AuthSessionMissingException) {
    return SessionExpiredFailure(cause: error);
  }
  if (error is AuthException) {
    return sessionExpired
        ? SessionExpiredFailure(cause: error)
        : ApiFailure(error.message, cause: error);
  }
  if (error is PostgrestException) {
    final authError =
        error.code == '401' ||
        error.code == 'PGRST301' ||
        error.message.toLowerCase().contains('jwt');
    return sessionExpired && authError
        ? SessionExpiredFailure(cause: error)
        : ApiFailure(error.message, cause: error);
  }
  return ApiFailure('$error', cause: error);
}
