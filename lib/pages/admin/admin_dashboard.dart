import '../../widgets/workspace_page.dart';
import '../../widgets/bill_deadline_builder.dart';
import 'payment_analytics_page.dart';

// ============================================================
// ADMIN DASHBOARD
// Notifikasi dibuka dari ikon lonceng kanan atas AppBar.
// Isi dashboard: Ringkasan Keuangan -> Grafik -> Pengeluaran per Kategori -> Transaksi Terbaru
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

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  // Menghitung total pemasukan pada bulan ini.
  double get totalIncome => transactions
      .where(
        (item) => item.type == 'Pemasukan' && !item.isDepositReceived && transactionInMonth(item, today),
      )
      .fold(0.0, (sum, item) => sum + item.amount);

  // Menghitung total pengeluaran pada bulan ini.
  double get totalExpense => transactions
      .where(
        (item) => item.type == 'Pengeluaran' && !item.isDepositRefund && transactionInMonth(item, today),
      )
      .fold(0.0, (sum, item) => sum + item.amount);

  // Deposit adalah uang titipan, bukan pemasukan sewa.
  double get depositNetMovement => transactions
      .where((item) => item.isDepositMovement && transactionInMonth(item, today))
      .fold<double>(0.0, (sum, item) => sum + (item.isDepositReceived ? item.amount : -item.amount));

  // Menghitung saldo operasional dari pemasukan sewa dikurangi pengeluaran.
  double get balance => totalIncome - totalExpense;

  // Membuka halaman sesuai jenis notifikasi yang dipilih admin.
  Future<void> _openNotification(AdminNotificationData notification) async {
    // Status baca sudah disimpan oleh NotificationBell sebelum halaman dibuka.
    Widget page;

    switch (notification.type) {
      case 'payment':
        page = const IuranPage();
        break;

      case 'booking':
        page = const AdminRoomPage();
        break;

      case 'account':
        page = const RegisteredUsersPage();
        break;

      case 'complaint':
      case 'complaint_created':
        page = const ComplaintsPage(isAdmin: true);
        break;

      case 'chat_message':
        page = const ChatPage(isAdmin: true);
        break;

      default:
        page = const IuranPage();
    }

    if (!mounted) return;

    // Membuka halaman tujuan berdasarkan jenis notifikasi.
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));

    // Memperbarui dashboard ketika kembali dari halaman tujuan.
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    AppDataScope.watch(context);
    // Menentukan nilai terbesar untuk skala grafik batang.
    final maxAmount = totalIncome > totalExpense ? totalIncome : totalExpense;

    return WorkspacePage(
      appBar: AppBar(
        title: const Text(
          'Dashboard Admin',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        // Ikon notifikasi berada di kanan atas AppBar.
        actions: [
          NotificationBell(
            isAdmin: true,
            onAdminNotificationTap: _openNotification,
          ),
          const SizedBox(width: 8),
        ],
      ),

      // Menu samping khusus admin.
      drawer: const AdminDrawer(),

      body: RefreshIndicator(
        // Tarik halaman ke bawah untuk memperbarui data.
        onRefresh: () async {
          await DbSync.refresh();
          if (mounted) setState(() {});
        },

        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const LiveDateTimeCard(),
            const SizedBox(height: 12),
            StayBanner(
              label: monthLabel(today),
              title: formatRupiah(balance),
              detail: 'Saldo bersih bulan ini',
            ),
            const SizedBox(height: 16),
            // Kartu ringkasan pemasukan dan pengeluaran.
            Row(
              children: [
                Expanded(
                  child: SummaryCard(
                    title: 'Pemasukan',
                    value: formatRupiah(totalIncome),
                    icon: Icons.trending_up,
                    color: Colors.green,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SummaryCard(
                    title: 'Pengeluaran',
                    value: formatRupiah(totalExpense),
                    icon: Icons.trending_down,
                    color: Colors.red,
                  ),
                ),
              ],
            ),
            if (depositNetMovement.abs() > 0.009)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Pergerakan deposit titipan bersih bulan ini: ${formatRupiah(depositNetMovement)}',
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ),

            BillDeadlineBuilder(
              bills: iuranList,
              builder: (context, now) {
                final visible = iuranList.where(
                  (bill) => bill.shownOnDashboard(now),
                );
                final unpaid = visible
                    .where((bill) => bill.status == stBelum)
                    .length;
                final waiting = visible
                    .where((bill) => bill.status == stProses)
                    .length;
                void openBills(String status) => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        IuranPage(initialStatus: status, withinDeadline: true),
                  ),
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 16),
                    Text(
                      'Pembayaran dalam tenggat',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: SummaryCard(
                            title: 'Perlu Konfirmasi',
                            value: '$waiting',
                            icon: Icons.fact_check_outlined,
                            color: Colors.indigo,
                            onTap: () => openBills(stProses),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SummaryCard(
                            title: 'Belum Dibayar',
                            value: '$unpaid',
                            icon: Icons.receipt_long_outlined,
                            color: Colors.deepOrange,
                            onTap: () => openBills(stBelum),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.meeting_room_outlined),
                        title: const Text('Kamar Kosong'),
                        subtitle: Text('${vacantCount()} kamar tersedia'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const RoomListPage(
                              isAdmin: true,
                              onlyVacant: true,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 22),

            const PaymentAnalyticsPanel(compact: true),
            const SizedBox(height: 22),
            const RentalAnalyticsPanel(compact: true),
            const SizedBox(height: 22),
            // Bagian grafik keuangan.
            SectionTitle(
              title: 'Grafik Keuangan',
              actionText: 'Lihat',
              onAction: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ReportPage()),
              ),
            ),

            const SizedBox(height: 10),

            // Grafik pemasukan.
            FinancialBar(
              title: 'Pemasukan',
              amount: totalIncome,
              maxAmount: maxAmount,
              color: Colors.green,
            ),

            // Grafik pengeluaran.
            FinancialBar(
              title: 'Pengeluaran',
              amount: totalExpense,
              maxAmount: maxAmount,
              color: Colors.red,
            ),

            const SizedBox(height: 10),

            // Rincian pengeluaran berdasarkan kategori.
            ExpenseBreakdownCard(month: today),

            const SizedBox(height: 10),

            // Menampilkan tiga transaksi terbaru.
            const SectionTitle(title: 'Transaksi Terbaru'),
            const SizedBox(height: 8),

            if (transactions.isEmpty)
              const EmptyState(
                icon: Icons.receipt_long_outlined,
                message: 'Belum ada transaksi tercatat.',
              ),
            ...transactions.take(3).map((t) => TransactionCard(transaction: t)),
          ],
        ),
      ),
    );
  }
}
