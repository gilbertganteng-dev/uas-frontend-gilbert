// ============================================================
// MODEL DATA (cetakan data / class)
// ============================================================

import '../core/constants.dart';
import '../core/helpers.dart'; // today (dipakai Room.daysLeft)

// Data satu transaksi keuangan (pemasukan / pengeluaran)
class TransactionData {
  int id;
  int? billId; // id unik (juga dipakai untuk mengurutkan dari yang terbaru)
  String date; // format dd/MM/yyyy
  String description; // keterangan transaksi
  String category; // kategori (lihat daftar kategori di constants.dart)
  String type; // 'Pemasukan' atau 'Pengeluaran'
  double amount; // nominal rupiah
  int? sourceIuranId; // relasi ke tagihan agar pembatalan pembayaran konsisten

  bool get isDepositReceived => category == 'security_deposit';
  bool get isDepositRefund => category == 'security_deposit_refund';
  bool get isDepositMovement => isDepositReceived || isDepositRefund;
  String get categoryLabel => switch (category) {
        'security_deposit' => 'Deposit penghuni (titipan)',
        'security_deposit_refund' => 'Pengembalian deposit penghuni',
        _ => category,
      };

  TransactionData({
    required this.id,
    required this.date,
    required this.description,
    required this.category,
    required this.type,
    required this.amount,
    this.sourceIuranId,
    this.billId,
  });
}

// Tagihan dan riwayat pembayaran penghuni.
class IuranData {
  int id;
  String residentName;
  String roomNumber;
  String iuranType;
  double amount;
  String dueDate;
  String status;
  String? paymentMethod;
  String? rejectNote;
  final DateTime? submittedAt;
  DateTime? paidAt;
  final DateTime? dashboardVisibleUntil;
  DateTime? bookingPaymentDeadline;
  DateTime? bookingDeadline; // Batas akhir booking setelah masa tenggang.
  DateTime? cashAppointmentAt;
  String? cashAppointmentNote;
  bool hasPaymentProof;
  bool isBooking;
  int extendMonths;
  int? roomId;
  int? userId;
  String kind;
  Map<String, dynamic>? pricingBreakdown;

  bool get outstanding => status == stBelum || status == stProses;
  DateTime? get dashboardCutoff {
    final timestamp = bookingDeadline ?? dashboardVisibleUntil;
    if (timestamp != null) return timestamp;
    final date = parseDate(dueDate);
    return date == null ? null : DateTime(date.year, date.month, date.day + 1);
  }
  bool pastDashboardDeadline(DateTime now) {
    // A submitted booking payment must remain visible until an admin confirms
    // or rejects it, even if the original 30-hour reservation cutoff passes.
    if (isBooking && status == stProses) return false;
    final cutoff = dashboardCutoff;
    return cutoff != null && !now.isBefore(cutoff);
  }
  bool shownOnDashboard(DateTime now) => outstanding && !pastDashboardDeadline(now);
  bool canSubmitPayment(DateTime now) => status == stBelum && (bookingDeadline == null || now.isBefore(bookingDeadline!));

  IuranData({
    required this.id, required this.residentName, required this.roomNumber,
    required this.iuranType, required this.amount, required this.dueDate,
    required this.status, this.paymentMethod, this.rejectNote, this.submittedAt,
    this.bookingPaymentDeadline, this.bookingDeadline, this.dashboardVisibleUntil, this.cashAppointmentAt,
    this.cashAppointmentNote, this.hasPaymentProof = false, this.isBooking = false,
    this.extendMonths = 0, this.roomId, this.userId, this.kind = 'monthly',
    this.pricingBreakdown,
  });
}

// Data akun pengguna (admin / penghuni)
class UserAccount {
  int? id; // ID pengguna di backend Laravel
  String username;
  String password;
  String name;
  String phone;
  String email;
  String role; // 'Admin' / 'Penghuni'

  UserAccount({
    this.id,
    required this.username,
    required this.password,
    required this.name,
    required this.phone,
    this.email = '',
    this.role = 'Penghuni',
  });
}

// Foto pada galeri tipe kamar.
class RoomTypePhotoData {
  final int id;
  final String category;
  final String url;
  final String? caption;
  const RoomTypePhotoData({required this.id, required this.category, required this.url, this.caption});
}

// Tipe kamar beserta karakteristik fisik, fasilitas, tarif, dan foto.
class RoomType {
  int? id;
  String name;
  bool ac;
  bool wcDalam;
  List<String> facilities;
  double price;
  double discount;
  double? sizeM2;
  String? bedType;
  String? wardrobeDescription;
  String? windowDescription;
  double electricityFee;
  double waterFee;
  double depositAmount;
  double extraFee;
  List<RoomTypePhotoData> photos;
  double averageRating;
  int reviewCount;
  int favoriteCount;

  RoomType({
    this.id, required this.name, required this.ac, required this.wcDalam,
    this.facilities = const [], required this.price, this.discount = 0,
    this.sizeM2, this.bedType, this.wardrobeDescription, this.windowDescription,
    this.electricityFee = 0, this.waterFee = 0, this.depositAmount = 0,
    this.extraFee = 0, this.photos = const [], this.averageRating = 0,
    this.reviewCount = 0, this.favoriteCount = 0,
  });

  double get finalPrice {
    final cents = (price * 100).round();
    final discountCents = (cents * discount / 100).round();
    return (cents - discountCents) / 100;
  }
  double monthlyUtilities(double fallback) => (electricityFee + waterFee) > 0 ? electricityFee + waterFee : fallback;
  double monthlyTotal(double utilities) => ((finalPrice * 100).round() + (monthlyUtilities(utilities) * 100).round()) / 100;
  double get oneTimeCharges => depositAmount + extraFee;
}

// Promo voucher yang dibaca dari backend. Nilainya tidak ditanam di halaman.
class PromoVoucher {
  final String code;
  final double discountPercent;
  final bool isActive;

  const PromoVoucher({
    required this.code,
    required this.discountPercent,
    this.isActive = true,
  });
}

// Data satu kamar kos
class Room {
  int? id; // ID kamar pada backend
  int? residentId; // ID penghuni bila kamar sedang direservasi/terisi
  int? roomTypeId; // ID tipe kamar pada backend
  String number; // nomor kamar
  int typeIndex; // index ke daftar roomTypes
  String status; // Kosong / Dipesan / Terisi
  String? residentName; // nama penghuni (null jika kosong)
  DateTime? checkIn; // tanggal mulai sewa
  DateTime? checkOut; // tanggal akhir sewa

  Room({
    this.id,
    this.residentId,
    this.roomTypeId,
    required this.number,
    required this.typeIndex,
    this.status = 'Kosong',
    this.residentName,
    this.checkIn,
    this.checkOut,
  });

  // Sisa hari masa sewa (negatif jika sudah lewat)
  int? get daysLeft => checkOut?.difference(today).inDays;

  // Mengosongkan kamar
  void clear() {
    status = 'Kosong';
    residentName = null;
    checkIn = null;
    checkOut = null;
  }
}

// Data laporan kerusakan / komplain dari penghuni (punya kategori)
class ComplaintData {
  final int id;
  final String residentName;
  final String roomNumber;
  final String category; // Air / Listrik / AC / Lampu / Lainnya
  final String description; // alasan / detail kerusakan
  final DateTime createdAt;
  final bool photoAvailable; // foto tersimpan di backend (diambil lewat complaints/{id}/photo)
  String status; // Menunggu, Diproses, Selesai, Ditolak
  final DateTime? scheduledAt;
  final double? estimatedCost;
  final double? actualCost;
  final String? maintenanceNotes;
  final DateTime? completedAt;

  ComplaintData({
    required this.id,
    required this.residentName,
    required this.roomNumber,
    required this.category,
    required this.description,
    required this.createdAt,
    this.photoAvailable = false,
    this.status = 'Menunggu',
    this.scheduledAt, this.estimatedCost, this.actualCost, this.maintenanceNotes, this.completedAt,
  });
}

// Data pengumuman / peraturan kos
class AnnouncementData {
  final int id;
  final String title;
  final String body;
  final DateTime createdAt;

  AnnouncementData({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
  });
}

// Notifikasi untuk admin
class AdminNotificationData {
  final int id;
  final String type; // booking, payment, complaint, account
  final String title;
  final String message;
  final DateTime createdAt;
  bool isRead; // sudah dibaca atau belum

  AdminNotificationData({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.createdAt,
    this.isRead = false,
  });
}

// Notifikasi untuk penghuni
class ResidentNotificationData {
  final int id;
  final String residentName; // penerima notifikasi
  final String type;
  final String title;
  final String message;
  final DateTime createdAt;
  bool isRead;

  ResidentNotificationData({
    required this.id,
    required this.residentName,
    this.type = 'notification',
    required this.title,
    required this.message,
    required this.createdAt,
    this.isRead = false,
  });
}
