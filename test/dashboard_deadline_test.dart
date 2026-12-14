import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kosan/core/core.dart';
import 'package:kosan/data/app_data.dart';
import 'package:kosan/models/models.dart';
import 'package:kosan/pages/admin/admin_dashboard.dart';
import 'package:kosan/pages/customer/customer_dashboard.dart';
import 'package:kosan/pages/customer/my_iuran_page.dart';
import 'package:kosan/pages/customer/payment_page.dart';
import 'package:kosan/services/api_service.dart';
import 'package:kosan/widgets/common_widgets.dart';

IuranData bill(
  int id, {
  String status = stBelum,
  String due = '15/01/2027',
  DateTime? cutoff,
  DateTime? booking,
  DateTime? paymentDue,
  int userId = 3,
}) => IuranData(
  id: id,
  residentName: 'Penghuni $id',
  userId: userId,
  roomNumber: 'A$id',
  iuranType: 'Sewa $id',
  amount: 100000.0 * id,
  dueDate: due,
  status: status,
  bookingPaymentDeadline: paymentDue,
  bookingDeadline: booking,
  isBooking: booking != null,
  dashboardVisibleUntil: cutoff,
);

void main() {
  final user = UserAccount(
    id: 3,
    username: 'putri',
    password: '',
    name: 'Putri',
    phone: '',
  );
  setUp(() {
    iuranList.clear();
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    ApiService.clientForTesting = MockClient(
      (_) async => http.Response('{"data":{"summary":{}}}', 200),
    );
  });
  tearDown(() {
    iuranList.clear();
    ApiService.clientForTesting = http.Client();
  });

  test(
    'booking payment remains available during the 6-hour grace and pending requests stay visible',
    () {
      final createdAt = DateTime(2027, 1, 5, 8);
      final paymentDue = createdAt.add(const Duration(hours: 24));
      final finalCutoff = createdAt.add(const Duration(hours: 30));
      final reservation = bill(
        90,
        booking: finalCutoff,
        paymentDue: paymentDue,
      );

      expect(
        reservation.canSubmitPayment(paymentDue.add(const Duration(hours: 5))),
        isTrue,
      );
      expect(
        reservation.shownOnDashboard(paymentDue.add(const Duration(hours: 5))),
        isTrue,
      );
      expect(reservation.canSubmitPayment(finalCutoff), isFalse);
      expect(reservation.shownOnDashboard(finalCutoff), isFalse);

      final submitted = bill(
        91,
        status: stProses,
        booking: finalCutoff,
        paymentDue: paymentDue,
      );
      expect(
        submitted.shownOnDashboard(finalCutoff.add(const Duration(days: 2))),
        isTrue,
      );
      expect(
        submitted.canSubmitPayment(finalCutoff.add(const Duration(days: 2))),
        isFalse,
      );
    },
  );

  test('calendar date is inclusive and an explicit billing timezone beats the device date', () {
    final local = bill(1, due: '31/12/2026');
    expect(local.shownOnDashboard(DateTime(2026, 12, 31, 23, 59, 59)), isTrue);
    expect(local.shownOnDashboard(DateTime(2027, 1, 1)), isFalse);
    final end = DateTime.parse('2027-01-01T00:00:00+07:00');
    final monthly = bill(2, due: '31/12/2026', cutoff: end);
    expect(
      monthly.shownOnDashboard(end.subtract(const Duration(milliseconds: 1))),
      isTrue,
    );
    expect(monthly.shownOnDashboard(end), isFalse);
    expect(monthly.canSubmitPayment(end), isTrue);
    expect(
      bill(3, status: stProses, cutoff: end).shownOnDashboard(end),
      isFalse,
    );
    expect(bill(4, status: stLunas).shownOnDashboard(end), isFalse);
    expect(bill(5, status: stKadaluarsa).shownOnDashboard(end), isFalse);
    final reservation = bill(6, booking: end);
    expect(reservation.shownOnDashboard(end), isFalse);
    expect(reservation.canSubmitPayment(end), isFalse);
    expect(bill(7, due: '-').shownOnDashboard(end), isTrue);
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets(
      'resident dashboard removes the booking at its cutoff and keeps the ledger at width $width',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 1150);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final now = clock.now();
        final deadline = now.add(const Duration(seconds: 4));
        iuranList.addAll([
          bill(1, booking: deadline),
          bill(2, cutoff: now.subtract(const Duration(days: 1))),
          bill(3, status: stProses, cutoff: now),
          bill(4, status: stLunas, cutoff: deadline),
          bill(5, cutoff: deadline, userId: 22),
        ]);
        await tester.pumpWidget(
          MaterialApp(home: CustomerDashboard(user: user)),
        );
        expect(find.text('Sewa 1 • Kamar A1'), findsOneWidget);
        expect(find.text('Bayar sekarang'), findsOneWidget);
        for (final id in [2, 3, 4, 5]) {
          expect(find.text('Sewa $id • Kamar A$id'), findsNothing);
        }
        await tester.pump(const Duration(seconds: 4));
        expect(find.text('Sewa 1 • Kamar A1'), findsNothing);
        expect(find.text('Tidak ada tagihan dalam tenggat.'), findsOneWidget);
        expect(iuranList.length, 5);
        expect(iuranList.first.status, stBelum);

        await tester.tap(find.widgetWithText(TextButton, 'Iuran Saya'));
        await tester.pumpAndSettle();
        expect(find.byType(MyIuranPage), findsOneWidget);
        expect(find.text('Sewa 3'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'admin counts and linked queue share the live cutoff; full view retains overdue submissions',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(500, 1400);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final now = clock.now();
      iuranList.addAll([
        bill(1, status: stProses, cutoff: now),
        bill(2, status: stProses, cutoff: now.add(const Duration(seconds: 6))),
      ]);
      await tester.pumpWidget(const MaterialApp(home: AdminDashboard()));
      final tile = find.widgetWithText(SummaryCard, 'Perlu Konfirmasi');
      expect(tester.widget<SummaryCard>(tile).value, '1');
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text('Penghuni 1'), findsNothing);
      expect(find.text('Penghuni 2'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('Penghuni 2'), findsNothing);
      await tester.tap(find.widgetWithText(FilterChip, 'Dalam tenggat'));
      await tester.pumpAndSettle();
      expect(find.text('Penghuni 1'), findsOneWidget);
      expect(find.text('Penghuni 2'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(tester.widget<SummaryCard>(tile).value, '0');
    },
  );

  testWidgets('a booking expiring in the confirmation dialog cannot submit', (
    tester,
  ) async {
    var writes = 0;
    var wallTime = DateTime(2027, 1, 5, 8);
    await withClock(Clock(() => wallTime), () async {
      ApiService.clientForTesting = MockClient((_) async {
        writes++;
        return http.Response('{}', 200);
      });
      final deadline = wallTime.add(const Duration(seconds: 3));
      final entry = bill(7, booking: deadline);
      iuranList.add(entry);
      // Pastikan kondisi awal tagihan memang masih dapat dibayar.
      expect(entry.canSubmitPayment(wallTime), isTrue);
      await tester.pumpWidget(
        MaterialApp(
          home: PaymentPage(
            iuran: entry,
            nowProvider: () => wallTime,
            initialMethod: 'QRIS',
          ),
        ),
      );
      expect(find.text('Pilih Metode Pembayaran'), findsOneWidget);
      expect(find.text('Batas pembayaran telah berakhir.'), findsNothing);

      // Metode QRIS dipilih langsung pada fixture test agar tidak bergantung
      // pada pilihan rekening global yang dapat berbeda antar lingkungan.
      final action = find.text('KIRIM PENGAJUAN SIMULASI');
      // ListView memakai child delegate lazy: tombol yang masih di bawah
      // viewport belum masuk widget tree. Scroll sampai tombol dibangun.
      await tester.scrollUntilVisible(
        action,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      expect(action, findsOneWidget);
      await tester.tap(action);
      await tester.pumpAndSettle();

      // Majukan jam melewati tenggat selama dialog konfirmasi terbuka.
      wallTime = wallTime.add(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
      await tester.tap(find.text('Ya, Lanjutkan'));
      await tester.pumpAndSettle();

      expect(writes, 0);
      expect(
        find.text('Batas pembayaran booking telah berakhir.'),
        findsOneWidget,
      );
      expect(action, findsNothing);
    });
  });
  testWidgets(
    'refresh replaces the scheduled deadline and resumed tabs recheck the clock',
    (tester) async {
      var wallTime = DateTime.utc(2027, 1, 5, 7);
      await withClock(Clock(() => wallTime), () async {
        iuranList.add(
          bill(18, cutoff: wallTime.add(const Duration(minutes: 1))),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: AppDataScope(child: CustomerDashboard(user: user)),
          ),
        );
        iuranList[0] = bill(18, cutoff: wallTime.add(const Duration(hours: 4)));
        notifyDataChanged();
        await tester.pump();
        wallTime = wallTime.add(const Duration(minutes: 2));
        await tester.pump(const Duration(minutes: 2));
        expect(find.text('Sewa 18 • Kamar A18'), findsOneWidget);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        wallTime = wallTime.add(const Duration(hours: 5));
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        expect(find.text('Sewa 18 • Kamar A18'), findsNothing);
        expect(find.text('Tidak ada tagihan dalam tenggat.'), findsOneWidget);
      });
    },
  );
}
