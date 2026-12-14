
// ============================================================
// DATA PRESENTATION (diisi dari REST API Laravel saat aplikasi dibuka)
//
// List ini hanya cache tampilan dalam memori. Backend Laravel adalah sumber
// kebenaran; semua perubahan bisnis harus dikirim ke endpoint API terlebih dahulu.
// ============================================================

import 'package:flutter/material.dart';

import '../core/helpers.dart';
import '../models/models.dart';

List<AdminNotificationData> adminNotifications = [];

List<ResidentNotificationData> residentNotifications = [];

List<ResidentNotificationData> notificationsFor(UserAccount u) {
  final name = u.name.toLowerCase();

  return residentNotifications
      .where((n) => n.residentName.toLowerCase() == name)
      .toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}

// Notifier agar halaman yang masih terbuka ikut memperbarui data bersama.
final ValueNotifier<int> appDataRevision = ValueNotifier<int>(0);

class AppDataScope extends InheritedNotifier<ValueNotifier<int>> {
  AppDataScope({super.key, required super.child}) : super(notifier: appDataRevision);
  static void watch(BuildContext context) {
    context.dependOnInheritedWidgetOfExactType<AppDataScope>();
  }
}

void notifyDataChanged() {
  appDataRevision.value++;
}

// Laporan kerusakan
List<ComplaintData> complaints = [];

// Pengumuman dan peraturan
List<AnnouncementData> announcements = [];

// Transaksi keuangan
List<TransactionData> transactions = [];

// Tagihan / iuran
List<IuranData> iuranList = [];

// Akun login
List<UserAccount> accounts = [];

// Tipe kamar
final List<RoomType> roomTypes = [];

// Daftar kamar
List<Room> rooms = [];

// Promo dikelola admin melalui API settings.
double durationDiscount6Months = 8;
double durationDiscount12Months = 15;

List<PromoVoucher> promoVouchers = const [];

// ---------- Fungsi bantu yang membaca data global ----------

// Rincian pengeluaran per kategori pada satu bulan.
List<MapEntry<String, double>> expenseBreakdown(DateTime month) {
  final map = <String, double>{};

  for (final t in transactions) {
    if (t.type == 'Pengeluaran' && transactionInMonth(t, month)) {
      map[t.category] = (map[t.category] ?? 0) + t.amount;
    }
  }

  return map.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
}

// Jumlah kamar kosong.
int vacantCount([int? typeIndex]) => rooms
    .where(
      (r) =>
          r.status == 'Kosong' &&
          (typeIndex == null || r.typeIndex == typeIndex),
    )
    .length;

// Daftar tagihan milik satu penghuni.
List<IuranData> iuranFor(UserAccount u) {
  return iuranList.where((bill) {
    if (u.id != null && bill.userId != null) {
      return bill.userId == u.id;
    }

    // Fallback untuk data demo/offline tanpa ID server.
    return u.id == null &&
        bill.residentName.toLowerCase() == u.name.toLowerCase();
  }).toList();
}

// Kamar dihubungkan melalui foreign key resident_id.
// Nama hanya digunakan sebagai fallback data demo tanpa ID.
Room? roomOf(UserAccount u) {
  for (final room in rooms) {
    if (u.id != null) {
      if (room.residentId == u.id) {
        return room;
      }
    } else if (room.residentName?.toLowerCase() ==
        u.name.toLowerCase()) {
      return room;
    }
  }

  return null;
}
