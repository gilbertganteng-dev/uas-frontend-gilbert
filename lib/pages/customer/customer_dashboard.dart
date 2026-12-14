import '../../widgets/workspace_page.dart';
import '../../widgets/bill_deadline_builder.dart';

// ============================================================
// CUSTOMER DASHBOARD (penghuni)
// Notifikasi dan pengumuman digabungkan dalam ikon lonceng kanan atas AppBar.
// Isi dashboard: Pengingat -> Kamar Saya -> Tagihan Saya -> Lapor Kerusakan
// ============================================================

import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import '../../models/models.dart';
import '../../services/db_sync.dart';
import '../../widgets/widgets.dart';
import '../../widgets/notification_bell.dart';
import '../../widgets/live_datetime_card.dart';
import '../pages.dart';

class CustomerDashboard extends StatefulWidget {
  final UserAccount user; // penghuni yang sedang login

  const CustomerDashboard({super.key, required this.user});

  @override
  State<CustomerDashboard> createState() => _CustomerDashboardState();
}

class _CustomerDashboardState extends State<CustomerDashboard> {
  // Membuka halaman lain lalu menyegarkan dashboard ketika kembali.
  void go(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page)).then((_) {
      if (mounted) setState(() {});
    });
  }

  // Menampilkan informasi kamar yang dimiliki pengguna.
  Widget _roomSection(UserAccount user, Room? room) {
    // Jika pengguna belum memiliki kamar, tampilkan ajakan untuk melihat kamar.
    if (room == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Belum memiliki kamar',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              const Text(
                'Lihat tipe, harga, diskon, dan kamar yang masih kosong, lalu booking.',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => go(RoomListPage(user: user)),
                  icon: const Icon(Icons.search),
                  label: const Text('Cek Kamar & Harga'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryGreen,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Mengambil tipe kamar berdasarkan indeks tipe yang dimiliki kamar.
    final type = room.typeIndex >= 0 && room.typeIndex < roomTypes.length
        ? roomTypes[room.typeIndex]
        : null;

    // Booking yang sudah terhubung ke akun tetap dianggap memiliki kamar.
    final isActive = room.status == 'Terisi';
    final isBooked = room.status == 'Dipesan';

    // Mengambil sisa masa sewa kamar.
    final days = room.daysLeft;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kamar ${room.number}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        type?.name ?? 'Kategori kamar',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                Pill(
                  text: isActive
                      ? 'Aktif'
                      : (isBooked ? 'Dipesan' : room.status),
                  color: isActive
                      ? Colors.green
                      : (isBooked ? Colors.orange : Colors.blueGrey),
                ),
              ],
            ),

            const Divider(height: 24),

            // Jika kamar aktif, tampilkan masa sewa dan tanggal check-in/check-out.
            if (isActive) ...[
              InfoRow(
                label: 'Masa sewa tersisa',
                value: days == null
                    ? '-'
                    : (days < 0 ? 'Sudah berakhir' : '$days hari'),
              ),
              if (room.checkIn != null)
                InfoRow(label: 'Check-in', value: formatDate(room.checkIn!)),
              if (room.checkOut != null)
                InfoRow(label: 'Check-out', value: formatDate(room.checkOut!)),
            ] else ...[
              // Jika belum aktif, tampilkan rencana masuk.
              if (room.checkIn != null)
                InfoRow(
                  label: 'Rencana masuk',
                  value: formatDate(room.checkIn!),
                ),
              const SizedBox(height: 6),
              const Text(
                'Status hunian mengikuti konfirmasi pengelola.',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _payments(List<IuranData> bills) {
    return BillDeadlineBuilder(
      bills: bills,
      builder: (context, now) {
        final visible =
            bills.where((bill) => bill.shownOnDashboard(now)).toList()
              ..sort((a, b) {
                if (a.status != b.status) return a.status == stBelum ? -1 : 1;
                final first = a.dashboardCutoff;
                final second = b.dashboardCutoff;
                if (first == null && second != null) return 1;
                if (second == null && first != null) return -1;
                final order = first != null && second != null
                    ? first.compareTo(second)
                    : 0;
                return order != 0 ? order : a.id.compareTo(b.id);
              });
        final theme = Theme.of(context);
        return Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.account_balance_wallet_outlined,
                      color: primaryGreen,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Pembayaran',
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    TextButton(
                      onPressed: () => go(MyIuranPage(user: widget.user)),
                      child: const Text('Iuran Saya'),
                    ),
                  ],
                ),
                if (visible.isEmpty) ...[
                  const Divider(),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Text('Tidak ada tagihan dalam tenggat.'),
                  ),
                ] else ...[
                  Text(
                    '${visible.length} tagihan dalam tenggat',
                    style: theme.textTheme.bodySmall,
                  ),
                  for (final bill in visible.take(3)) ...[
                    const Divider(height: 24),
                    Text(
                      '${bill.iuranType} • Kamar ${bill.roomNumber}',
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatRupiah(bill.amount),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: inkGreen,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (bill.isBooking && bill.bookingPaymentDeadline != null)
                      Text('Pembayaran awal (24 jam): ${formatDateTime(bill.bookingPaymentDeadline!.toLocal())}'),
                    Text(
                      bill.isBooking && bill.bookingDeadline != null
                          ? 'Batas akhir booking (30 jam): ${formatDateTime(bill.bookingDeadline!.toLocal())}'
                          : bill.bookingDeadline != null
                          ? 'Batas booking ${formatDateTime(bill.bookingDeadline!.toLocal())}'
                          : parseDate(bill.dueDate) == null
                          ? 'Tenggat belum tersedia'
                          : 'Jatuh tempo ${bill.dueDate}',
                    ),
                    const SizedBox(height: 10),
                    if (bill.status == stBelum) ...[
                      if (bill.rejectNote?.trim().isNotEmpty == true)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Alasan penolakan: ${bill.rejectNote}',
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                        ),
                      FilledButton.icon(
                        onPressed: () => go(PaymentPage(iuran: bill)),
                        icon: const Icon(Icons.payment_outlined),
                        label: const Text('Bayar sekarang'),
                      ),
                    ] else
                      const Pill(
                        text: 'Menunggu verifikasi',
                        color: Colors.indigo,
                      ),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  // Membuat tombol akses cepat berbentuk kartu kecil.
  Widget _quickAction(IconData icon, String title, VoidCallback onTap) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: lightGreen,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: primaryGreen),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppDataScope.watch(context);
    // Mengambil data pengguna yang sedang login.
    final user = widget.user;

    final assignedRoom = roomOf(user);
    final today = DateTime.now();
    final residentBills = iuranFor(user);
    final extensionInProgress = assignedRoom != null && residentBills.any((bill) =>
        bill.roomId == assignedRoom.id && bill.kind == 'extension' && bill.outstanding);
    final overdueRent = assignedRoom != null && !extensionInProgress && residentBills.any((bill) =>
        bill.roomId == assignedRoom.id && bill.kind == 'monthly' &&
        bill.status == stBelum && parseDate(bill.dueDate) != null &&
        parseDate(bill.dueDate)!.isBefore(DateTime(today.year, today.month, today.day)));
    final checkout = assignedRoom?.checkOut;
    final stayEnded = !extensionInProgress && checkout != null &&
        DateTime(checkout.year, checkout.month, checkout.day)
            .isBefore(DateTime(today.year, today.month, today.day));
    final room = (overdueRent || stayEnded) ? null : assignedRoom;
    final payments = _payments(iuranFor(user));
    final roomDetails = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Kamar Saya', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        _roomSection(user, room),
        const SizedBox(height: 12),
        _quickAction(
          Icons.history,
          'Riwayat Saya',
          () => go(MyIuranPage(user: user, initialTab: 1)),
        ),
        const SizedBox(height: 8),
        _quickAction(
          Icons.rate_review_outlined,
          'Isi Ulasan',
          () => go(const ResidentReviewsPage()),
        ),
        const SizedBox(height: 8),
        _quickAction(
          Icons.build_outlined,
          'Lapor Kerusakan',
          () => go(ComplaintsPage(user: user)),
        ),
      ],
    );

    return WorkspacePage(
      appBar: AppBar(
        title: const Text(
          'Dashboard Penghuni',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        // Ikon notifikasi berada di kanan atas.
        // Isi daftar mencakup notifikasi akun dan pengumuman.
        actions: const [NotificationBell(), SizedBox(width: 8)],
      ),

      // Menu samping khusus penghuni.
      drawer: CustomerDrawer(user: user),

      body: RefreshIndicator(
        // Tarik ke bawah untuk mengambil data terbaru.
        onRefresh: () async {
          await DbSync.refresh();
          if (mounted) setState(() {});
        },

        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            const LiveDateTimeCard(),
            const SizedBox(height: 12),
            StayBanner(
              label: 'Hunian saya',
              title: user.name,
              detail: room == null
                  ? 'Pilih kamar untuk mulai menyewa'
                  : 'Kamar ${room.number} • ${room.status}',
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 740) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      payments,
                      const SizedBox(height: 20),
                      roomDetails,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 6, child: payments),
                    const SizedBox(width: 18),
                    Expanded(flex: 5, child: roomDetails),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
