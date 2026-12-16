import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../errors/app_failure.dart';
import '../network/supabase_service.dart';

/// Penjaga kesegaran sesi.
///
/// Dipakai saat app dibuka kembali (`resumed`): token yang kedaluwarsa selama
/// app di background di-refresh **dengan timeout**. Kegagalan jaringan tidak
/// membuang sesi; kegagalan auth membersihkannya supaya gate mengarahkan ke
/// halaman login.
class SessionGuard {
  const SessionGuard({
    required this.getSession,
    required this.refresh,
    required this.signOut,
  });

  /// Baca session tersimpan tanpa memicu request (mis. `currentSession`).
  final Session? Function() getSession;

  /// Refresh token ke server.
  final Future<void> Function() refresh;

  /// Bersihkan sesi lokal (tanpa request).
  final Future<void> Function() signOut;

  /// True bila sesi ada dan (setelah refresh) masih berlaku.
  Future<bool> ensureFresh({
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final session = getSession();
    if (session == null) return false;
    if (!session.isExpired) return true;

    try {
      await refresh().timeout(timeout);
      return true;
    } on TimeoutException catch (error) {
      throw NetworkFailure(cause: error);
    } on AuthRetryableFetchException catch (error) {
      throw NetworkFailure(cause: error);
    } on AuthException catch (error) {
      try {
        await signOut();
      } catch (_) {
        // Biarkan failure asli dilempar; request berikutnya akan mencoba lagi.
      }
      throw SessionExpiredFailure(cause: error);
    }
  }
}

/// Penanda "sesi baru saja berakhir".
///
/// UI mendengarkan nilai ini untuk menampilkan notifikasi global
/// ("Sesi kamu berakhir") sebelum router mengarahkan ke halaman login.
class SessionExpiredNotice extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

final sessionExpiredNoticeProvider =
    NotifierProvider<SessionExpiredNotice, int>(SessionExpiredNotice.new);

/// Guard produksi. Tanpa Supabase (`.env` kosong) → guard no-op.
final sessionGuardProvider = Provider<SessionGuard>((ref) {
  final client = ref.watch(supabaseServiceProvider).client;
  if (client == null) {
    return SessionGuard(
      getSession: () => null,
      refresh: () async {},
      signOut: () async {},
    );
  }
  return SessionGuard(
    getSession: () => client.auth.currentSession,
    refresh: () async {
      await client.auth.refreshSession();
    },
    signOut: () async {
      ref.read(sessionExpiredNoticeProvider.notifier).bump();
      await client.auth.signOut(scope: SignOutScope.local);
    },
  );
});
