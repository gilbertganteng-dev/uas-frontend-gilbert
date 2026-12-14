import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosan/pages/admin/payment_analytics_page.dart';
import 'package:kosan/services/api_service.dart';

http.Response reportResponse({
  required Map<String, Object?> summary,
  List<Map<String, Object?>> residents = const [],
  List<Map<String, Object?>> outstanding = const [],
  List<Map<String, Object?>> trend = const [],
}) {
  return http.Response(jsonEncode({
    'data': {
      'from': '2026-06-01',
      'to': '2026-11-30',
      'as_of': '2026-11-24',
      'timezone': 'Asia/Jakarta',
      'near_due_days': 3,
      'summary': summary,
      'residents': residents,
      'outstanding': outstanding,
      'trend': trend,
    },
  }), 200);
}

Future<void> openReport(WidgetTester tester) async {
  await tester.pumpWidget(const MaterialApp(home: PaymentAnalyticsPage()));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await ApiService.setToken('test-token');
  });

  testWidgets('report loads real API counts, defaults to H-3, and retries errors', (tester) async {
    var attempts = 0;
    ApiService.clientForTesting = MockClient((request) async {
      expect(request.url.queryParameters['near_due_days'], '3');
      attempts++;
      if (attempts == 1) {
        return http.Response('{"message":"Gagal memuat laporan"}', 503);
      }
      return reportResponse(
        summary: {
          'overdue_residents': 2, 'overdue_bills': 3, 'overdue_amount': '1500000.00',
          'late_residents': 4, 'near_due_residents': 5,
          'pending_overdue_residents': 1, 'pending_overdue_bills': 1,
          'unknown_payment_dates': 0,
        },
        trend: [{'month': '2026-11', 'late_count': 4, 'near_due_count': 5}],
      );
    });

    await openReport(tester);
    expect(find.text('Gagal memuat laporan'), findsOneWidget);
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    for (final label in ['2 penghuni', '4 penghuni', '5 penghuni']) {
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }
    expect(find.text('H-3 sampai H-0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('overdue list shows the resident identity and late submission timing', (tester) async {
    const resident = {
      'user_id': 17, 'name': 'Siti Rahma', 'phone': '081234567890',
      'email': 'siti@example.test', 'room': 'A-03', 'room_type': 'Premium',
    };
    ApiService.clientForTesting = MockClient((_) async => reportResponse(
      summary: {
        'overdue_residents': 0, 'overdue_bills': 0, 'overdue_amount': '0.00',
        'late_residents': 1, 'near_due_residents': 0,
        'pending_overdue_residents': 1, 'pending_overdue_bills': 1,
        'unknown_payment_dates': 0,
      },
      residents: [{
        ...resident, 'late_count': 1, 'near_due_count': 0, 'overdue_count': 0,
        'pending_count': 1, 'max_late_days': 2, 'late_rate': 100.0,
        'average_late_days': 2.0, 'trend': [], 'payments': [],
      }],
      outstanding: [{
        ...resident, 'bill_id': 91, 'due_date': '2026-11-22',
        'amount': '500000.00', 'days_overdue': 2, 'status': 'pending',
        'submitted_at': '2026-11-24T03:00:00+00:00',
        'days_from_due_at_submission': 2,
      }],
    ));

    await openReport(tester);
    final heading = find.textContaining('Tunggakan saat ini');
    final section = find.ancestor(of: heading, matching: find.byType(ExpansionTile));
    final billNumber = find.descendant(of: section, matching: find.textContaining('Tagihan #91'));

    expect(section, findsOneWidget);
    expect(billNumber, findsNothing);
    await tester.ensureVisible(heading);
    await tester.pumpAndSettle();
    await tester.tap(heading);
    await tester.pumpAndSettle();
    expect(billNumber, findsOneWidget);

    final row = find.ancestor(of: billNumber, matching: find.byType(ListTile));
    expect(row, findsOneWidget);
    for (final value in [
      'Siti Rahma', 'Kamar A-03', 'Premium', '081234567890',
      'ID penghuni 17', 'siti@example.test', 'Pengajuan terlambat 2 hari',
      'Pembayaran menunggu verifikasi',
    ]) {
      expect(find.descendant(of: row, matching: find.textContaining(value)), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('24-month chart fits a narrow screen and handles zero counts', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final months = List.generate(24, (i) {
      final date = DateTime(2025, i + 1);
      final month = '${date.year}-${date.month.toString().padLeft(2, '0')}';
      return {'month': month, 'late_count': 0, 'near_due_count': 0};
    });
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: PaymentTrendChart(rows: months)),
    ));
    await tester.pumpAndSettle();
    expect(find.text('2025-01'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
