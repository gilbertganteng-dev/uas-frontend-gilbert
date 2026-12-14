
import 'package:flutter_test/flutter_test.dart';
import 'package:kosan/core/constants.dart';
import 'package:kosan/data/data.dart';
import 'package:kosan/models/models.dart';

void main() {
  setUp(() {
    rooms.clear();
    roomTypes.clear();
    iuranList.clear();
  });

  test('a booked room is already linked to its resident on the dashboard', () {
    final resident = UserAccount(
      id: 12,
      username: 'siti',
      password: '',
      name: 'Siti Rahma',
      phone: '081234567890',
    );

    final bookedRoom = Room(
      id: 31,
      residentId: resident.id,
      roomTypeId: 3,
      number: 'A-03',
      typeIndex: 0,
      status: 'Dipesan',
    );

    rooms.add(bookedRoom);

    expect(roomOf(resident), same(bookedRoom));
  });

  test('an old booking never exposes a room now assigned to another resident', () {
    final formerResident = UserAccount(
      id: 12,
      username: 'siti',
      password: '',
      name: 'Siti Rahma',
      phone: '081234567890',
    );

    rooms.add(
      Room(
        id: 31,
        residentId: 99,
        roomTypeId: 3,
        number: 'A-03',
        typeIndex: 0,
        status: 'Dipesan',
      ),
    );

    iuranList.add(
      IuranData(
        id: 900,
        residentName: 'Siti Rahma',
        roomNumber: 'A-03',
        iuranType: 'Sewa 6 Bulan',
        amount: 5000000,
        dueDate: '01/12/2026',
        status: stBelum,
        userId: formerResident.id,
        roomId: 31,
        kind: 'booking',
      ),
    );

    expect(roomOf(formerResident), isNull);
  });
}
