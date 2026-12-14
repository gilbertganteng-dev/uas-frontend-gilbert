import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kosan/core/core.dart';
import 'package:kosan/data/data.dart';
import 'package:kosan/models/models.dart';
import 'package:kosan/pages/admin/admin_dashboard.dart';
import 'package:kosan/pages/admin/payment_review_page.dart';
import 'package:kosan/pages/shared/room_list_page.dart';
import 'package:kosan/pages/shared/booking_page.dart';
import 'package:kosan/services/api_service.dart';

void main() {
  final catalogScroll = find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  );
  final savedFee = utilityFee;

  setUp(() {
    utilityFee = 100000;
    roomTypes.addAll([
      RoomType(name: 'Standar', ac: false, wcDalam: false, price: 750000),
      RoomType(
        name: 'Premium',
        ac: true,
        wcDalam: true,
        price: 1000000,
        discount: 10,
      ),
    ]);
    rooms.addAll([
      Room(number: 'A-01', typeIndex: 0),
      Room(number: 'B-01', typeIndex: 1),
      Room(number: 'B-02', typeIndex: 1, status: 'Terisi', residentId: 13),
    ]);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    ApiService.clientForTesting = MockClient(
      (_) async => http.Response('{"data": []}', 200),
    );
  });
  tearDown(() {
    utilityFee = savedFee;
    roomTypes.clear();
    rooms.clear();
    iuranList.clear();
    ApiService.clientForTesting = http.Client();
  });

  test(
    'monthly catalog uses the server discount rounding before utilities',
    () {
      final type = RoomType(
        name: 'Studio',
        ac: true,
        wcDalam: false,
        price: 100.05,
        discount: 10,
      );
      expect(type.finalPrice, 90.04);
      expect(type.monthlyTotal(20.15), 110.19);
    },
  );

  for (final width in [360.0, 1280.0]) {
    testWidgets(
      'catalog combines availability, facilities, search and total budget at width $width',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 1000);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(const MaterialApp(home: RoomListPage()));

        final search = find.widgetWithText(
          TextField,
          'Cari tipe atau nomor kamar',
        );
        final budget = find.widgetWithText(
          TextField,
          'Anggaran maksimal per bulan',
        );
        await tester.enterText(search, 'b-0');
        for (final label in ['AC', 'WC dalam', 'Hanya kosong']) {
          await tester.tap(find.widgetWithText(FilterChip, label));
          await tester.pumpAndSettle();
        }
        await tester.enterText(budget, '999.999');
        await tester.pumpAndSettle();
        expect(find.text('0 kamar cocok'), findsOneWidget);
        await tester.enterText(budget, '1.000.000');
        await tester.pumpAndSettle();
        expect(find.text('1 kamar cocok'), findsOneWidget);
        expect(find.text('Rp 1.000.000'), findsOneWidget);
        expect(find.text('B-01 • Kosong'), findsOneWidget);
        expect(find.text('B-02 • Terisi'), findsNothing);
        await tester.enterText(budget, '-50');
        await tester.pumpAndSettle();
        expect(find.text('Masukkan nominal rupiah bulat.'), findsOneWidget);
        await tester.tap(find.text('Hapus filter'));
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(budget).controller!.text, isEmpty);
        expect(find.text('Standar'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'a current resident can browse vacant rooms without starting a second booking',
    (tester) async {
      final user = UserAccount(
        id: 13,
        username: 'lia',
        password: '',
        name: 'Lia',
        phone: '',
      );
      await tester.pumpWidget(
        MaterialApp(home: RoomListPage(user: user, onlyVacant: true)),
      );
      final chip = find.text('A-01 • Kosong');
      expect(
        tester
            .widget<InkWell>(
              find.ancestor(of: chip, matching: find.byType(InkWell)).first,
            )
            .onTap,
        isNull,
      );
      await tester.scrollUntilVisible(chip, 200, scrollable: catalogScroll);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.byType(RoomListPage), findsOneWidget);
      expect(find.text('B-02 • Terisi'), findsNothing);
    },
  );

  testWidgets('selecting a filtered room keeps its original booking category', (
    tester,
  ) async {
    final user = UserAccount(
      id: 5,
      username: 'budi',
      password: '',
      name: 'Budi',
      phone: '',
    );
    await tester.pumpWidget(MaterialApp(home: RoomListPage(user: user)));
    await tester.enterText(
      find.widgetWithText(TextField, 'Cari tipe atau nomor kamar'),
      'b-01',
    );
    await tester.pumpAndSettle();
    final target = find.text('B-01 • Kosong');
    await tester.scrollUntilVisible(target, 180, scrollable: catalogScroll);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
    final booking = tester.widget<BookingPage>(find.byType(BookingPage));
    expect(booking.room, same(rooms[1]));
    expect(booking.room.typeIndex, 1);
  });

  testWidgets('invalid utility input stays editable without sending a write', (
    tester,
  ) async {
    ApiService.clientForTesting = MockClient(
      (request) async => fail('Unexpected request: ${request.method}'),
    );
    await tester.pumpWidget(
      const MaterialApp(home: RoomListPage(isAdmin: true)),
    );
    await tester.tap(find.byTooltip('Edit tarif utilitas'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'salah');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('maks. 2 desimal'), findsOneWidget);
    expect(utilityFee, 100000);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'dashboard opens pending queue in submission order and search opens the correct bill',
    (tester) async {
      IuranData bill(int id, String status, [DateTime? submitted]) => IuranData(
        id: id,
        residentName: 'Penghuni $id',
        roomNumber: 'C-0$id',
        iuranType: 'Iuran Bulanan',
        amount: 750000,
        dueDate: formatDate(clock.now().add(const Duration(days: 7))),
        status: status,
        submittedAt: submitted,
      );
      iuranList.addAll([
        bill(10, stProses),
        bill(11, stBelum),
        bill(12, stProses, DateTime(2026, 12, 1, 10)),
        bill(13, stProses, DateTime(2026, 12, 1, 9)),
      ]);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(560, 1800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const MaterialApp(home: AdminDashboard()));
      await tester.tap(find.text('Perlu Konfirmasi'));
      await tester.pumpAndSettle();
      expect(find.text('Penghuni 11'), findsNothing);
      double top(int id) => tester.getTopLeft(find.text('Penghuni $id')).dy;
      expect(top(13), lessThan(top(12)));
      expect(top(12), lessThan(top(10)));
      await tester.enterText(find.byType(TextField), '#12');
      await tester.pumpAndSettle();
      expect(find.text('Penghuni 13'), findsNothing);
      await tester.tap(find.text('Periksa Pembayaran'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<PaymentReviewPage>(find.byType(PaymentReviewPage))
            .iuran
            .id,
        12,
      );
      expect(find.text('01/12/2026 10:00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
