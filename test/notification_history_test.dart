import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosan/data/data.dart';
import 'package:kosan/models/models.dart';
import 'package:kosan/services/api_service.dart';
import 'package:kosan/services/auth_session.dart';
import 'package:kosan/widgets/notification_bell.dart';

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    adminNotifications.clear();
    residentNotifications.clear();
    AuthSession.currentUser = AuthSession.userFromJson({
      'id': 1,
      'name': 'Budi',
      'role': 'resident',
    });
  });
  tearDown(() async {
    await AuthSession.signOutLocal();
  });

  for (final admin in [false, true]) {
    testWidgets(
      'read action moves ${admin ? 'admin' : 'resident'} notification to persistent history',
      (tester) async {
        if (admin) {
          AuthSession.currentUser = AuthSession.userFromJson({
            'id': 1,
            'role': 'admin',
          });
        }
        await ApiService.setToken('test-token');
        var isRead = false;
        var patchCount = 0;
        ApiService.clientForTesting = MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer test-token');
          if (request.method == 'PATCH') {
            isRead = true;
            patchCount++;
          }
          if (request.method == 'GET') {
            expect(request.url.queryParameters['status'], 'all');
            return http.Response(
              jsonEncode({
                'data': [
                  {
                    'id': 7,
                    'title': 'Pembayaran diterima',
                    'message': 'Pesan lengkap',
                    'type': 'payment',
                    'is_read': isRead,
                    'created_at': '2026-11-24T03:00:00Z',
                  },
                ],
                'meta': {'last_page': 1},
              }),
              200,
            );
          }
          return http.Response('{"data": {"is_read": true}}', 200);
        });
        if (admin) {
          adminNotifications.add(
            AdminNotificationData(
              id: 7,
              type: 'payment',
              title: 'Pembayaran diterima',
              message: 'Pesan lengkap',
              createdAt: DateTime(2026, 11, 24),
            ),
          );
        } else {
          residentNotifications.add(
            ResidentNotificationData(
              id: 7,
              residentName: 'Budi',
              title: 'Pembayaran diterima',
              message: 'Pesan lengkap',
              createdAt: DateTime(2026, 11, 24),
            ),
          );
        }
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              appBar: AppBar(actions: [NotificationBell(isAdmin: admin)]),
            ),
          ),
        );
        await tester.tap(find.byTooltip('Notifikasi'));
        await tester.pumpAndSettle();
        expect(find.text('Belum dibaca (1)'), findsOneWidget);
        await tester.tap(find.text('Pembayaran diterima'));
        await tester.pumpAndSettle();
        expect(patchCount, 1);
        expect(find.textContaining('Pesan lengkap'), findsOneWidget);
        await tester.tap(find.text('Tutup'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Notifikasi'));
        await tester.pumpAndSettle();
        expect(find.text('Semua notifikasi sudah dibaca.'), findsOneWidget);
        expect(find.text('Pembayaran diterima'), findsNothing);
        await tester.tap(find.text('Riwayat'));
        await tester.pumpAndSettle();
        expect(find.text('Pembayaran diterima'), findsOneWidget);
        await tester.tap(find.text('Pembayaran diterima'));
        await tester.pumpAndSettle();
        expect(patchCount, 1); // Opening history must not rewrite read_at.
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('failed read-all preserves unread messages and exposes retry', (
    tester,
  ) async {
    await ApiService.setToken('test-token');
    residentNotifications.add(
      ResidentNotificationData(
        id: 1,
        residentName: 'Budi',
        title: 'Belum dibaca',
        message: 'Pesan',
        createdAt: DateTime(2026),
      ),
    );
    ApiService.clientForTesting = MockClient(
      (_) async => http.Response('{"message":"Server tidak tersedia"}', 503),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(appBar: AppBar(actions: const [NotificationBell()])),
      ),
    );
    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tandai semua dibaca'));
    await tester.pumpAndSettle();
    expect(find.text('Server tidak tersedia'), findsOneWidget);
    expect(find.text('Belum dibaca (1)'), findsOneWidget);
    expect(residentNotifications.single.isRead, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  test('sign out clears private notification and billing caches', () async {
    adminNotifications.add(
      AdminNotificationData(
        id: 1,
        type: 'payment',
        title: 'Private',
        message: 'Private',
        createdAt: DateTime(2026),
      ),
    );
    await AuthSession.signOutLocal();
    expect(adminNotifications, isEmpty);
    expect(residentNotifications, isEmpty);
    expect(AuthSession.currentUser, isNull);
  });
}
