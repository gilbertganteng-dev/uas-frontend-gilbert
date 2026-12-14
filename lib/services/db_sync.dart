// Laravel API repository adapter.
// The old implementation polled sync.php and wrote whole table rows from the client.
// This class now only reads authorized API resources. Every write must call a business endpoint.

import 'package:flutter/foundation.dart';
import '../core/constants.dart';
import '../data/data.dart';
import '../models/models.dart';
import 'api_service.dart';
import 'auth_session.dart';

class DbSync {
  DbSync._();

  static String? lastError;
  static final needsRefresh = ValueNotifier<bool>(false);
  static int _readSequence = 0;
  static int _appliedSequence = 0;

  /// The write already committed. A refresh failure must never invite a second write.
  static Future<void> refreshAfterWrite() async {
    final user = AuthSession.currentUser;
    try {
      await loadAll();
    } catch (_) {
      if (AuthSession.currentUser == user) needsRefresh.value = true;
    }
  }

  static int _int(dynamic value, [int fallback = 0]) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static double _double(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  static bool _bool(dynamic value) =>
      value == true || value == 1 || value == '1';

  static DateTime? _date(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString())?.toLocal();
  }

  static String _dateLabel(dynamic value) {
    final date = _date(value);
    if (date == null) return value?.toString() ?? '-';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  static String _roomStatus(dynamic value) =>
      switch ((value ?? '').toString().toLowerCase()) {
        'available' => 'Kosong',
        'booked' => 'Dipesan',
        'occupied' => 'Terisi',
        'maintenance' => 'Perbaikan',
        _ => (value ?? 'Kosong').toString(),
      };

  static String _billStatus(dynamic value) =>
      switch ((value ?? '').toString().toLowerCase()) {
        'unpaid' => stBelum,
        'pending' => stProses,
        'paid' => stLunas,
        'expired' => stKadaluarsa,
        _ => (value ?? stBelum).toString(),
      };

  static String _billKindLabel(Map<String, dynamic> bill) {
    final kind = (bill['kind'] ?? 'monthly').toString();
    final months = _int(bill['duration_months'], 1);
    final extensions = _int(bill['extend_months'], months);
    return switch (kind) {
      'booking' => 'Sewa $months Bulan',
      'extension' => 'Perpanjang $extensions Bulan',
      _ => 'Iuran Bulanan',
    };
  }

  static String? _paymentMethodLabel(dynamic value) =>
      switch ((value ?? '').toString()) {
        'bank_transfer' => 'Transfer Bank',
        'cash' => 'Tunai (janji temu)',
        'ewallet' => 'QRIS (simulasi)',
        'other' => 'Lainnya',
        '' => null,
        _ => value.toString(),
      };

  static String _transactionType(dynamic value) =>
      (value ?? '').toString().toLowerCase() == 'income'
      ? 'Pemasukan'
      : 'Pengeluaran';

  static String _complaintStatus(dynamic value) =>
      switch ((value ?? '').toString().toLowerCase()) {
        'open' => 'Menunggu',
        'in_progress' => 'Diproses',
        'resolved' => 'Selesai',
        'rejected' => 'Ditolak',
        _ => (value ?? 'Menunggu').toString(),
      };

  static Future<Map<String, dynamic>> _get(String path) => ApiService.get(path);

  static Future<List<Map<String, dynamic>>> _list(String path) async {
    final response = await _get(path);
    final data = response['data'];
    if (data is! List) throw const ApiException('Daftar data dari server tidak valid.');
    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Future<List<Map<String, dynamic>>> _allPages(String path) async {
    final result = <Map<String, dynamic>>[];
    var page = 1;
    var lastPage = 1;
    do {
      final separator = path.contains('?') ? '&' : '?';
      final response = await _get('$path${separator}per_page=100&page=$page');
      final data = response['data'];
      if (data is! List) throw const ApiException('Halaman data dari server tidak valid.');
      result.addAll(data.whereType<Map>().map((item) => Map<String, dynamic>.from(item)));
      final meta = response['meta'];
      lastPage = meta is Map ? _int(meta['last_page'], 1) : 1;
      page++;
    } while (page <= lastPage);
    return result;
  }

  /// Loads public room catalog only; used by the guest room browsing screen.
  static Future<void> loadPublicCatalog() async {
    final user = AuthSession.currentUser;
    final sequence = ++_readSequence;
    final results = await Future.wait([
      _list('room-types'),
      _allPages('rooms'),
      _get('settings'),
    ]);
    if (AuthSession.currentUser != user || sequence < _appliedSequence) return;
    _appliedSequence = sequence;
    _applyRoomTypes(results[0] as List<Map<String, dynamic>>);
    _applyRooms(results[1] as List<Map<String, dynamic>>);
    _applySettings((results[2] as Map<String, dynamic>)['data']);
    lastError = null;
    notifyDataChanged();
  }

  /// Loads the API resources permitted for the current signed-in user.
  static Future<void> loadAll() async {
    final sequence = ++_readSequence;
    final sessionUser = AuthSession.currentUser;
    if (AuthSession.currentUser == null ||
        await ApiService.getToken() == null) {
      await loadPublicCatalog();
      return;
    }

    try {
      if (sessionUser == null || AuthSession.currentUser != sessionUser) return;
      final admin = sessionUser.role == 'Admin';
      final futures = <Future<dynamic>>[
        _list('room-types'),
        _allPages('rooms'),
        _get('settings'),
        _allPages('bills'),
        _allPages('complaints'),
        _allPages('announcements'),
        _allPages('notifications?status=all'),
      ];
      if (admin) {
        futures.add(_allPages('transactions'));
        futures.add(_allPages('users'));
      }
      final results = await Future.wait(futures);
      if (AuthSession.currentUser != sessionUser || sequence < _appliedSequence) return;
      _appliedSequence = sequence;
      var index = 0;
      final types = results[index++] as List<Map<String, dynamic>>;
      final roomRows = results[index++] as List<Map<String, dynamic>>;
      final settingResponse = results[index++] as Map<String, dynamic>;
      final billRows = results[index++] as List<Map<String, dynamic>>;
      final complaintRows = results[index++] as List<Map<String, dynamic>>;
      final announcementRows = results[index++] as List<Map<String, dynamic>>;
      final notificationRows = results[index++] as List<Map<String, dynamic>>;

      _applyRoomTypes(types);
      _applyRooms(roomRows);
      _applySettings(settingResponse['data']);
      _applyBills(billRows);
      _applyComplaints(complaintRows);
      _applyAnnouncements(announcementRows);
      _applyNotifications(notificationRows, admin: admin);
      if (admin) {
        _applyTransactions(results[index++] as List<Map<String, dynamic>>);
        _applyAccounts(results[index] as List<Map<String, dynamic>>);
      } else {
        accounts
          ..clear()
          ..add(AuthSession.currentUser!);
        transactions.clear();
      }
      lastError = null;
      needsRefresh.value = false;
      notifyDataChanged();
    } catch (error) {
      lastError = error.toString();
      rethrow;
    }
  }

  static void _applySettings(dynamic data) {
    if (data is! Map) return;
    utilityFee = _double(data['utility_fee']);
    durationDiscount6Months = _double(data['duration_discount_6_months'] ?? 8);
    durationDiscount12Months = _double(data['duration_discount_12_months'] ?? 15);
    kosLocationName = (data['kos_name'] ?? kosLocationName).toString();
    kosAddress = (data['kos_address'] ?? '').toString();
    kosLatitude = data['kos_latitude'] == null ? null : _double(data['kos_latitude']);
    kosLongitude = data['kos_longitude'] == null ? null : _double(data['kos_longitude']);
    ownerPhone = (data['owner_phone'] ?? ownerPhone).toString();
    bankInfo = (data['demo_bank_name'] ?? bankInfo).toString();
    bankNumber = (data['demo_bank_account'] ?? bankNumber).toString();
    bankHolder = (data['demo_account_holder'] ?? bankHolder).toString();
    final vouchers = data['vouchers'];
    if (vouchers is List) {
      promoVouchers = vouchers.whereType<Map>().map((row) => PromoVoucher(
        code: (row['code'] ?? '').toString(),
        discountPercent: _double(row['discount_percent']),
        isActive: _bool(row['available'] ?? row['is_active']),
      )).where((voucher) => voucher.code.isNotEmpty).toList();
    }
  }

  static void _applyRoomTypes(List<Map<String, dynamic>> rows) {
    roomTypes
      ..clear()
      ..addAll(rows.map((row) {
        final photoRows = row['photos'] is List ? row['photos'] as List : const [];
        return RoomType(
          id: _int(row['id']),
          name: (row['name'] ?? '').toString(),
          ac: _bool(row['has_ac']),
          wcDalam: _bool(row['has_private_bathroom']),
          facilities: row['facilities'] is List
              ? (row['facilities'] as List).map((value) => value.toString()).toList()
              : <String>[
                  if (_bool(row['has_ac'])) 'AC',
                  if (_bool(row['has_private_bathroom'])) 'WC Dalam',
                ],
          price: _double(row['price']),
          discount: _double(row['discount_percent']),
          sizeM2: row['size_m2'] == null ? null : _double(row['size_m2']),
          bedType: row['bed_type']?.toString(),
          wardrobeDescription: row['wardrobe_description']?.toString(),
          windowDescription: row['window_description']?.toString(),
          electricityFee: _double(row['electricity_fee']),
          waterFee: _double(row['water_fee']),
          depositAmount: _double(row['deposit_amount']),
          extraFee: _double(row['extra_fee']),
          photos: photoRows.whereType<Map>().map((photo) => RoomTypePhotoData(
            id: _int(photo['id']),
            category: (photo['category'] ?? 'room').toString(),
            url: (photo['url'] ?? '').toString(),
            caption: photo['caption']?.toString(),
          )).where((photo) => photo.url.isNotEmpty).toList(),
          averageRating: _double(row['average_rating']),
          reviewCount: _int(row['review_count']),
          favoriteCount: _int(row['favorite_count']),
        );
      }));
  }

  static void _applyRooms(List<Map<String, dynamic>> rows) {
    rooms
      ..clear()
      ..addAll(
        rows.map((row) {
          final roomType = row['room_type'] is Map
              ? Map<String, dynamic>.from(row['room_type'])
              : <String, dynamic>{};
          final resident = row['resident'] is Map
              ? Map<String, dynamic>.from(row['resident'])
              : <String, dynamic>{};
          final roomTypeId = _int(roomType['id'], -1);
          final typeIndex = roomTypes.indexWhere(
            (type) => type.id == roomTypeId,
          );
          return Room(
            id: _int(row['id']),
            residentId: resident['id'] == null ? null : _int(resident['id']),
            roomTypeId: roomTypeId < 0 ? null : roomTypeId,
            number: (row['number'] ?? '').toString(),
            typeIndex: typeIndex < 0 ? 0 : typeIndex,
            status: _roomStatus(row['status']),
            residentName: resident['name']?.toString(),
            checkIn: _date(row['check_in']),
            checkOut: _date(row['check_out']),
          );
        }),
      );
  }

  static void _applyBills(List<Map<String, dynamic>> rows) {
    iuranList
      ..clear()
      ..addAll(
        rows.map((row) {
          final room = row['room'] is Map
              ? Map<String, dynamic>.from(row['room'])
              : <String, dynamic>{};
          final resident = row['resident'] is Map
              ? Map<String, dynamic>.from(row['resident'])
              : <String, dynamic>{};
          final roomId = room['id'] == null ? null : _int(room['id']);
          final userId = resident['id'] == null ? null : _int(resident['id']);
          final kind = (row['kind'] ?? 'monthly').toString();
          final method = row['payment_method'];
          final bill = IuranData(
            id: _int(row['id']),
            residentName: (resident['name'] ?? '').toString(),
            roomNumber: (room['number'] ?? '').toString(),
            iuranType: _billKindLabel(row),
            amount: _double(row['amount']),
            dueDate: _dateLabel(row['due_date']),
            status: _billStatus(row['status']),
            paymentMethod: _paymentMethodLabel(method),
            submittedAt: _date(row['payment_submitted_at']),
            bookingPaymentDeadline: _date(row['booking_payment_deadline']),
            bookingDeadline: _date(row['booking_deadline']),
            dashboardVisibleUntil: _date(row['dashboard_visible_until']),
            cashAppointmentAt: _date(row['cash_appointment_at']),
            cashAppointmentNote: row['cash_appointment_note']?.toString(),
            hasPaymentProof: _bool(row['has_payment_proof']),
            isBooking: kind == 'booking',
            extendMonths: _int(row['extend_months']),
            roomId: roomId,
            userId: userId,
            kind: kind,
            pricingBreakdown: row['pricing_breakdown'] is Map
                ? Map<String, dynamic>.from(row['pricing_breakdown'])
                : null,
          );
          bill.rejectNote = row['reject_note']?.toString();
          bill.paidAt = _date(row['paid_at']);
          return bill;
        }),
      );
  }

  static void _applyTransactions(List<Map<String, dynamic>> rows) {
    transactions
      ..clear()
      ..addAll(
        rows.map((row) {
          final id = _int(row['id']);
          final billId = row['bill_id'] == null ? null : _int(row['bill_id']);
          return TransactionData(
            id: id,
            billId: billId,
            sourceIuranId: billId,
            date: _dateLabel(row['date']),
            description: (row['description'] ?? '').toString(),
            category: (row['category'] ?? '').toString(),
            type: _transactionType(row['type']),
            amount: _double(row['amount']),
          );
        }),
      );
  }

  static void _applyComplaints(List<Map<String, dynamic>> rows) {
    complaints
      ..clear()
      ..addAll(
        rows.map((row) {
          final resident = row['resident'] is Map
              ? Map<String, dynamic>.from(row['resident'])
              : <String, dynamic>{};
          final room = row['room'] is Map
              ? Map<String, dynamic>.from(row['room'])
              : <String, dynamic>{};
          return ComplaintData(
            id: _int(row['id']),
            residentName: (resident['name'] ?? '').toString(),
            roomNumber: (room['number'] ?? '').toString(),
            category: (row['category'] ?? '').toString(),
            description: (row['description'] ?? '').toString(),
            createdAt: _date(row['created_at']) ?? DateTime.now(),
            photoAvailable: _bool(row['photo_available']),
            status: _complaintStatus(row['status']),
            scheduledAt: _date(row['scheduled_at']),
            estimatedCost: row['estimated_cost'] == null ? null : _double(row['estimated_cost']),
            actualCost: row['actual_cost'] == null ? null : _double(row['actual_cost']),
            maintenanceNotes: row['maintenance_notes']?.toString(),
            completedAt: _date(row['completed_at']),
          );
        }),
      );
  }

  static void _applyAnnouncements(List<Map<String, dynamic>> rows) {
    announcements
      ..clear()
      ..addAll(
        rows.map(
          (row) => AnnouncementData(
            id: _int(row['id']),
            title: (row['title'] ?? '').toString(),
            body: (row['body'] ?? '').toString(),
            createdAt: _date(row['created_at']) ?? DateTime.now(),
          ),
        ),
      );
  }

  /// Refresh only notifications after marking read; unrelated endpoints cannot
  /// prevent the badge/history from updating.
  static Future<void> loadNotifications() async {
    final user = AuthSession.currentUser;
    if (user == null) return;
    final rows = await _allPages('notifications?status=all');
    if (AuthSession.currentUser != user) return;
    _applyNotifications(rows, admin: user.role == 'Admin');
    notifyDataChanged();
  }

  static void _applyNotifications(
    List<Map<String, dynamic>> rows, {
    required bool admin,
  }) {
    final userName = AuthSession.currentUser?.name ?? '';
    if (admin) {
      adminNotifications
        ..clear()
        ..addAll(
          rows.map(
            (row) => AdminNotificationData(
              id: _int(row['id']),
              type: (row['type'] ?? '').toString(),
              title: (row['title'] ?? '').toString(),
              message: (row['message'] ?? '').toString(),
              createdAt: _date(row['created_at']) ?? DateTime.now(),
              isRead: _bool(row['is_read']),
            ),
          ),
        );
      residentNotifications.clear();
    } else {
      residentNotifications
        ..clear()
        ..addAll(
          rows.map(
            (row) => ResidentNotificationData(
              id: _int(row['id']),
              residentName: userName,
              type: (row['type'] ?? 'notification').toString(),
              title: (row['title'] ?? '').toString(),
              message: (row['message'] ?? '').toString(),
              createdAt: _date(row['created_at']) ?? DateTime.now(),
              isRead: _bool(row['is_read']),
            ),
          ),
        );
      adminNotifications.clear();
    }
  }

  static void _applyAccounts(List<Map<String, dynamic>> rows) {
    accounts
      ..clear()
      ..addAll(rows.map((row) => AuthSession.userFromJson(row)));
  }

  static Future<void> refresh() => loadAll();
}
