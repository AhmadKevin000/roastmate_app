import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:pbl_sem5/core/auth/session_guard.dart';
import 'package:pbl_sem5/core/errors/app_failure.dart';

/// Session palsu dengan klaim `exp` di JWT — `isExpired` dibaca dari situ.
Session _session({required int exp}) {
  final payload = base64Url
      .encode(utf8.encode('{"exp": $exp}'))
      .replaceAll('=', '');
  return Session(
    accessToken: 'eyJhbGciOiJIUzI1NiJ9.$payload.signature',
    tokenType: 'bearer',
    user: User.fromJson(<String, dynamic>{'id': 'user-test'})!,
  );
}

int _futureSeconds([int days = 1]) =>
    DateTime.now().add(Duration(days: days)).millisecondsSinceEpoch ~/ 1000;

int _pastSeconds() =>
    DateTime.now().subtract(const Duration(hours: 2)).millisecondsSinceEpoch ~/
    1000;

void main() {
  group('SessionGuard.ensureFresh', () {
    test('tanpa session → false, refresh tidak dipanggil', () async {
      var refreshed = 0;
      final guard = SessionGuard(
        getSession: () => null,
        refresh: () async => refreshed++,
        signOut: () async {},
      );

      expect(await guard.ensureFresh(), isFalse);
      expect(refreshed, 0);
    });

    test('session masih berlaku → true tanpa refresh', () async {
      var refreshed = 0;
      final guard = SessionGuard(
        getSession: () => _session(exp: _futureSeconds()),
        refresh: () async => refreshed++,
        signOut: () async {},
      );

      expect(await guard.ensureFresh(), isTrue);
      expect(refreshed, 0);
    });

    test('expired + refresh sukses → true', () async {
      var refreshed = 0;
      final guard = SessionGuard(
        getSession: () => _session(exp: _pastSeconds()),
        refresh: () async => refreshed++,
        signOut: () async {},
      );

      expect(await guard.ensureFresh(), isTrue);
      expect(refreshed, 1);
    });

    test(
      'expired + refresh gagal auth → signOut dipanggil, sesi mati',
      () async {
        var signedOut = 0;
        final guard = SessionGuard(
          getSession: () => _session(exp: _pastSeconds()),
          refresh: () async => throw const AuthApiException('invalid_grant'),
          signOut: () async => signedOut++,
        );

        await expectLater(
          guard.ensureFresh(),
          throwsA(isA<SessionExpiredFailure>()),
        );
        expect(signedOut, 1);
      },
    );

    test(
      'expired + gangguan jaringan → NetworkFailure, sesi TIDAK dibuang',
      () async {
        var signedOut = 0;
        final guard = SessionGuard(
          getSession: () => _session(exp: _pastSeconds()),
          refresh: () async => throw AuthRetryableFetchException(),
          signOut: () async => signedOut++,
        );

        await expectLater(guard.ensureFresh(), throwsA(isA<NetworkFailure>()));
        expect(signedOut, 0);
      },
    );

    test('refresh menggantung melewati timeout → NetworkFailure', () async {
      final guard = SessionGuard(
        getSession: () => _session(exp: _pastSeconds()),
        refresh: () => Future<void>.delayed(const Duration(seconds: 5)),
        signOut: () async {},
      );

      await expectLater(
        guard.ensureFresh(timeout: const Duration(milliseconds: 20)),
        throwsA(isA<NetworkFailure>()),
      );
    });
  });
}
