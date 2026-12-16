import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../network/cloud_call_guard.dart';
import '../network/supabase_service.dart';
import 'session_guard.dart';

/// State sesi user (D-29).
class AuthState {
  const AuthState({
    this.userId,
    this.email,
    this.displayName,
    this.unavailable = false,
  });

  /// null = belum login.
  final String? userId;
  final String? email;

  /// Nama tampilan dari `profiles.display_name`; null sampai dimuat.
  final String? displayName;

  /// true = Supabase tidak dikonfigurasi (`.env` kosong) — fitur akun
  /// ditampilkan sebagai nonaktif.
  final bool unavailable;

  bool get loggedIn => userId != null;
}

extension on String? {
  bool get isNotNullOrEmpty => this != null && this!.trim().isNotEmpty;
}

/// Controller sesi auth. Membaca session awal Supabase lalu mendengarkan
/// perubahan (login/logout).
class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    final service = ref.watch(supabaseServiceProvider);
    final client = service.client;
    if (client == null) {
      return const AuthState(unavailable: true);
    }

    // Dengarkan perubahan sesi (login, logout, refresh token).
    client.auth.onAuthStateChange.listen((data) {
      state = _stateFromSession(client);
      if (data.event == AuthChangeEvent.initialSession ||
          data.event == AuthChangeEvent.signedIn) {
        _refreshDisplayName();
      }
    });

    return _stateFromSession(client);
  }

  AuthState _stateFromSession(SupabaseClient client) {
    final session = client.auth.currentSession;
    final user = session?.user;
    return AuthState(userId: user?.id, email: user?.email);
  }

  /// Login email + sandi. Melempar `AuthApiException` bila kredensial salah.
  Future<void> signIn(String email, String password) async {
    final client = _requireClient();
    await client.auth.signInWithPassword(email: email, password: password);
    state = _stateFromSession(client);
    await _refreshDisplayName();
  }

  /// Daftar akun baru. Melempar `AuthApiException` bila email terpakai.
  Future<void> signUp(String email, String password) async {
    final client = _requireClient();
    await client.auth.signUp(email: email, password: password);
    // Session bisa langsung terbentuk (email confirmation off) atau belum.
    state = _stateFromSession(client);
    await _refreshDisplayName();
  }

  /// Ambil `display_name` dari tabel `profiles` dan masukkan ke state.
  /// Gagal (offline/tabel belum ada) diabaikan — nama fallback ke email.
  Future<void> _refreshDisplayName() async {
    final client = ref.read(supabaseServiceProvider).client;
    final userId = state.userId;
    if (client == null || userId == null) return;

    try {
      final rows = await client
          .from('profiles')
          .select('display_name')
          .eq('user_id', userId)
          .limit(1);
      final name = rows.isEmpty ? null : rows.first['display_name'] as String?;
      if (!name.isNotNullOrEmpty) return;
      state = AuthState(
        userId: state.userId,
        email: state.email,
        displayName: name,
      );
    } catch (_) {
      // Nama tetap null; UI fallback ke prefix email.
    }
  }

  /// Simpan nama baru ke `profiles` lalu muat ulang state.
  Future<void> updateDisplayName(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final client = _requireClient();
    final userId = state.userId;
    if (userId == null) throw StateError('Harus masuk untuk ubah nama.');

    // Lewat guard yang sama dengan jalur cloud lain: token mati → sesi
    // dibersihkan, bukan sekadar snackbar "gagal".
    await guardCloudCall<void>(
      call: () async {
        await client.from('profiles').upsert(<String, Object?>{
          'user_id': userId,
          'display_name': trimmed,
        });
      },
      sessionExpired: () {
        final session = client.auth.currentSession;
        return session == null || session.isExpired;
      },
      onSessionExpired: () async {
        ref.read(sessionExpiredNoticeProvider.notifier).bump();
        await client.auth.signOut(scope: SignOutScope.local);
      },
    );
    await _refreshDisplayName();
  }

  Future<void> signOut() async {
    final client = _requireClient();
    await client.auth.signOut();
    state = const AuthState();
  }

  SupabaseClient _requireClient() {
    final client = ref.read(supabaseServiceProvider).client;
    if (client == null) {
      throw StateError('Supabase tidak terkonfigurasi (.env).');
    }
    return client;
  }
}

/// Provider global sesi auth.
final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
