import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/auth/auth_controller.dart';
import '../core/auth/session_guard.dart';
import '../core/theme/roastmate_theme.dart';
import '../inference/inference_pipeline.dart';
import 'router/app_router.dart';

/// Root widget aplikasi Roastmate.
///
/// Menyediakan [MaterialApp] + tema; navigasi ditangani [appRouter] (GoRouter).
///
/// **Auth gate (D-30):** widget ini mendengarkan `authControllerProvider` dan
/// memompa state ke [AuthGateListenable] — redirect router membaca state itu
/// untuk memaksa login di first-run/logout.
///
/// **Sesi kedaluwarsa:** saat app kembali dari background, [SessionGuard]
/// menyegarkan token (dengan timeout). Gagal auth → sesi dibersihkan → gate
/// mengarahkan ke login sambil menampilkan notifikasi global.
class RoastmateApp extends ConsumerStatefulWidget {
  const RoastmateApp({super.key});

  @override
  ConsumerState<RoastmateApp> createState() => _RoastmateAppState();
}

class _RoastmateAppState extends ConsumerState<RoastmateApp>
    with WidgetsBindingObserver {
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  /// Guard anti tumpang tindih saat app di-resume berkali-kali.
  bool _checkingSession = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Pompa state auth awal sebelum frame pertama — mencegah flash Beranda
    // sesaat sebelum gate mengarahkan ke /login.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AuthGateListenable.instance.update(ref.read(authControllerProvider));
      // Prewarm inference: salin/hash model + spawn worker sebelum scan
      // pertama, supaya analisis pertama tidak terasa berat.
      ref.read(inferencePipelineProvider).warmUp();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshSession());
    }
  }

  /// Segarkan token yang mungkin kedaluwarsa selama app di background.
  ///
  /// Gagal jaringan sengaja diabaikan: sesi dipertahankan dan layar yang
  /// meminta data menampilkan pesan "koneksi" dengan tombol coba lagi.
  Future<void> _refreshSession() async {
    if (_checkingSession) return;
    _checkingSession = true;
    try {
      await ref.read(sessionGuardProvider).ensureFresh();
    } catch (e) {
      debugPrint('[Auth] cek sesi saat resume: $e');
    } finally {
      _checkingSession = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Dengarkan perubahan sesi (login/logout/restore) → refresh router.
    ref.listen<AuthState>(authControllerProvider, (prev, next) {
      AuthGateListenable.instance.update(next);
    });

    // Notifikasi sekali tampil untuk semua layar: sesi berakhir bukan karena
    // user menekan "Keluar".
    ref.listen<int>(sessionExpiredNoticeProvider, (prev, next) {
      if (prev == null || next <= prev) return;
      _messengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Sesi kamu berakhir. Silakan masuk lagi.'),
          ),
        );
    });

    return MaterialApp.router(
      title: 'Roastmate',
      theme: roastmateTheme,
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messengerKey,
      routerConfig: appRouter,
    );
  }
}
