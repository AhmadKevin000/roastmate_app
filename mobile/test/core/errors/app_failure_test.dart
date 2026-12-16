import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:pbl_sem5/core/errors/app_failure.dart';

void main() {
  group('userMessage', () {
    test('sesi berakhir → arahkan login ulang', () {
      expect(
        userMessage(const SessionExpiredFailure()),
        contains('Sesi kamu berakhir'),
      );
    });

    test('gangguan jaringan → bukan pesan sesi', () {
      final message = userMessage(const NetworkFailure());
      expect(message, contains('Koneksi'));
      expect(message, isNot(contains('masuk lagi')));
    });

    test('error tak dikenal → pesan generik, raw tidak bocor', () {
      final message = userMessage(Exception('AuthException: JWT expired'));
      expect(message, 'Terjadi kesalahan. Coba lagi.');
      expect(message, isNot(contains('JWT')));
    });
  });

  group('mapCloudError', () {
    test('timeout → NetworkFailure', () {
      final failure = mapCloudError(
        TimeoutException('lambat'),
        sessionExpired: true,
      );
      expect(failure, isA<NetworkFailure>());
    });

    test('AuthRetryableFetchException → NetworkFailure walau sesi expired', () {
      final failure = mapCloudError(
        AuthRetryableFetchException(),
        sessionExpired: true,
      );
      expect(failure, isA<NetworkFailure>());
    });

    test('AuthException + sesi expired → SessionExpiredFailure', () {
      final failure = mapCloudError(
        const AuthException('JWT expired'),
        sessionExpired: true,
      );
      expect(failure, isA<SessionExpiredFailure>());
    });

    test('AuthException + sesi masih valid → ApiFailure', () {
      final failure = mapCloudError(
        const AuthException('invalid input'),
        sessionExpired: false,
      );
      expect(failure, isA<ApiFailure>());
    });

    test('AuthSessionMissingException → SessionExpiredFailure', () {
      final failure = mapCloudError(
        AuthSessionMissingException(),
        sessionExpired: false,
      );
      expect(failure, isA<SessionExpiredFailure>());
    });

    test('Postgrest 401 + sesi expired → SessionExpiredFailure', () {
      final failure = mapCloudError(
        const PostgrestException(message: 'JWT expired', code: 'PGRST301'),
        sessionExpired: true,
      );
      expect(failure, isA<SessionExpiredFailure>());
    });

    test('Postgrest 401 + sesi valid → ApiFailure', () {
      final failure = mapCloudError(
        const PostgrestException(message: 'JWT expired', code: 'PGRST301'),
        sessionExpired: false,
      );
      expect(failure, isA<ApiFailure>());
    });

    test('AppFailure diteruskan apa adanya', () {
      const original = NetworkFailure();
      expect(
        identical(mapCloudError(original, sessionExpired: true), original),
        isTrue,
      );
    });
  });

  test('isSessionExpired hanya true untuk SessionExpiredFailure', () {
    expect(isSessionExpired(const SessionExpiredFailure()), isTrue);
    expect(isSessionExpired(const NetworkFailure()), isFalse);
    expect(isSessionExpired(const ApiFailure('x')), isFalse);
  });
}
