import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:pbl_sem5/core/errors/app_failure.dart';
import 'package:pbl_sem5/core/network/cloud_call_guard.dart';

void main() {
  group('guardCloudCall', () {
    test('hasil normal diteruskan apa adanya', () async {
      final result = await guardCloudCall<int>(
        call: () async => 42,
        sessionExpired: () => false,
        onSessionExpired: () async {},
      );

      expect(result, 42);
    });

    test('melewati batas waktu → NetworkFailure', () async {
      await expectLater(
        guardCloudCall<void>(
          call: () => Future<void>.delayed(const Duration(seconds: 5)),
          sessionExpired: () => false,
          onSessionExpired: () async {},
          timeout: const Duration(milliseconds: 20),
        ),
        throwsA(isA<NetworkFailure>()),
      );
    });

    test('sesi expired → onSessionExpired dipanggil sekali', () async {
      var signedOut = 0;
      await expectLater(
        guardCloudCall<void>(
          call: () async => throw const AuthException('JWT expired'),
          sessionExpired: () => true,
          onSessionExpired: () async => signedOut++,
        ),
        throwsA(isA<SessionExpiredFailure>()),
      );

      expect(signedOut, 1);
    });

    test('gangguan jaringan → NetworkFailure tanpa membuang sesi', () async {
      var signedOut = 0;
      await expectLater(
        guardCloudCall<void>(
          call: () async => throw AuthRetryableFetchException(),
          sessionExpired: () => true,
          onSessionExpired: () async => signedOut++,
        ),
        throwsA(isA<NetworkFailure>()),
      );

      expect(signedOut, 0);
    });

    test('signOut gagal tidak menutupi error asli', () async {
      await expectLater(
        guardCloudCall<void>(
          call: () async => throw const AuthException('JWT expired'),
          sessionExpired: () => true,
          onSessionExpired: () async => throw StateError('storage rusak'),
        ),
        throwsA(isA<SessionExpiredFailure>()),
      );
    });
  });
}
