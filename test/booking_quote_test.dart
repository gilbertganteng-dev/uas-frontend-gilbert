import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosan/data/app_data.dart';
import 'package:kosan/models/models.dart';
import 'package:kosan/pages/shared/booking_page.dart';
import 'package:kosan/services/api_service.dart';

void main() {
  testWidgets('only the latest verified quote can enable booking', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final responses = <Completer<http.Response>>[];
    ApiService.clientForTesting = MockClient((req) {
      final response = Completer<http.Response>();
      responses.add(response);
      return response.future;
    });
    roomTypes.add(
      RoomType(id: 1, name: 'Standard', ac: false, wcDalam: false, price: 100),
    );
    addTearDown(roomTypes.clear);
    final room = Room(id: 7, roomTypeId: 1, number: '101', typeIndex: 0);
    final resident = UserAccount(
      id: 3,
      username: 'test',
      password: '',
      name: 'Penguji',
      phone: '',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: BookingPage(room: room, user: resident),
      ),
    );
    await tester.pump();
    final duration = tester.widget<DropdownButtonFormField<int>>(
      find.byType(DropdownButtonFormField<int>),
    );
    duration.onChanged!(3);
    await tester.pump();
    expect(responses.length, 2);
    responses[1].complete(
      http.Response('{"message":"Harga belum tersedia"}', 503),
    );
    await tester.pump();
    responses[0].complete(
      http.Response(
        jsonEncode({
          'data': {
            'total': '100.00',
            'rent_total': '100.00',
            'rent_after_room_discount': '100.00',
            'utility_fee_total': '0.00',
          },
        }),
        200,
      ),
    );
    await tester.pump();
    final action = find.widgetWithText(ElevatedButton, 'KONFIRMASI BOOKING');
    await tester.scrollUntilVisible(
      action,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.widget<ElevatedButton>(action).onPressed, isNull);
    expect(find.text('Harga belum tersedia'), findsOneWidget);
  });
}
