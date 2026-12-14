import '../../widgets/workspace_page.dart';
import '../../widgets/bill_deadline_builder.dart';
// ============================================================
// IURAN & REMINDER (admin)
// Sudah menggabungkan fitur "Pengingat Jatuh Tempo":
// ringkasan terlambat, keterangan jatuh tempo per tagihan, dan kirim reminder.
// ============================================================

import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import '../../models/models.dart';
import '../../widgets/widgets.dart';
import '../../services/api_service.dart';
import '../../services/db_sync.dart';
import '../pages.dart';

class IuranPage extends StatefulWidget {
  const IuranPage({
    super.key,
    this.initialStatus = 'Semua',
    this.withinDeadline = false,
  });

  final String initialStatus;
  final bool withinDeadline;

  @override
  State<IuranPage> createState() => _IuranPageState();
}

class _IuranPageState extends State<IuranPage> {
  late String filter = widget.initialStatus;
  late bool _withinDeadline = widget.withinDeadline;
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  int _compareBills(IuranData a, IuranData b) {
    int group(IuranData bill) {
      if (bill.status == stProses) return 0;
      if (bill.status == stBelum) return 1;
      return 2;
    }

    final priority = group(a).compareTo(group(b));
    if (priority != 0) return priority;
    if (!a.outstanding) return b.id.compareTo(a.id);

    DateTime? orderDate(IuranData bill) => bill.status == stProses
        ? bill.submittedAt
        : bill.bookingDeadline ?? parseDate(bill.dueDate);

    final first = orderDate(a);
    final second = orderDate(b);
    if (first == null && second != null) return 1;
    if (first != null && second == null) return -1;
    final byDate = first == null || second == null
        ? 0
        : first.compareTo(second);
    return byDate == 0 ? a.id.compareTo(b.id) : byDate;
  }

  // Reminder dibuat sebagai notifikasi di backend agar tersimpan lintas perangkat.
  Future<void> remindAll() async {
    final targets = iuranList.where((i) => i.status == stBelum).toList();
    if (targets.isEmpty) {
      showMessage(context, 'Tidak ada tagihan yang perlu diingatkan.');
      return;
    }
    final ok = await confirmAction(
      context,
      'Kirim reminder?',
      'Reminder dikirim ke ${targets.length} tagihan yang belum dibayar.',
    );
    if (!ok) return;
    var sent = 0;
    try {
      for (final bill in targets) {
        await ApiService.post(
          'bills/${bill.id}/remind',
          const <String, dynamic>{},
        );
        sent++;
      }
      await DbSync.refreshAfterWrite();
      if (mounted) showMessage(context, 'Reminder dikirim ke $sent tagihan.');
    } on ApiException catch (error) {
      if (mounted) {
        showMessage(
          context,
          'Sebagian reminder terkirim ($sent). ${error.message}',
        );
      }
      await DbSync.refreshAfterWrite();
    }
  }

  Future<void> _markCashPaid(IuranData bill) async {
    try {
      if (!await confirmAction(
        context,
        'Catat pembayaran tunai?',
        'Pastikan Anda sudah menerima ${formatRupiah(bill.amount)} dari ${bill.residentName}.',
      )) {
        return;
      }
      await ApiService.post('bills/${bill.id}/cash', const <String, dynamic>{});
      await DbSync.refreshAfterWrite();
      if (mounted) showMessage(context, 'Pembayaran tunai dikonfirmasi.');
      if (mounted) setState(() {});
    } on ApiException catch (error) {
      await DbSync.refreshAfterWrite();
      if (mounted) showMessage(context, error.message);
    }
  }

  Future<void> _unpay(IuranData bill) async {
    final ok = await confirmAction(
      context,
      'Batalkan pembayaran?',
      'Sistem akan membuat transaksi pembalik dan memperbarui status kamar bila diperlukan.',
    );
    if (!ok) return;
    try {
      await ApiService.post(
        'bills/${bill.id}/unpay',
        const <String, dynamic>{},
      );
      await DbSync.refreshAfterWrite();
      if (mounted) {
        showMessage(
          context,
          'Pembayaran dibatalkan dengan riwayat keuangan tetap tersimpan.',
        );
      }
      if (mounted) setState(() {});
    } on ApiException catch (error) {
      if (mounted) showMessage(context, error.message);
    }
  }

  // Tombol aksi di tiap kartu sesuai status pembayaran
  Widget statusActions(IuranData iuran) {
    // Menunggu konfirmasi -> admin periksa pembayaran
    if (iuran.status == stProses) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => PaymentReviewPage(iuran: iuran),
              ),
            );
            if (mounted) setState(() {});
          },
          icon: const Icon(Icons.fact_check_outlined),
          label: const Text('Periksa Pembayaran'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
          ),
        ),
      );
    }

    // Belum dibayar -> kirim reminder atau tandai dibayar (bayar langsung/tunai)
    if (iuran.status == stBelum) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                try {
                  await ApiService.post(
                    'bills/${iuran.id}/remind',
                    const <String, dynamic>{},
                  );
                  await DbSync.refreshAfterWrite();
                  if (mounted) {
                    showMessage(
                      context,
                      'Reminder dikirim ke ${iuran.residentName}.',
                    );
                  }
                  if (mounted) setState(() {});
                } on ApiException catch (error) {
                  if (mounted) showMessage(context, error.message);
                }
              },
              icon: const Icon(Icons.notifications_none),
              label: const Text('Reminder'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              onPressed: () => _markCashPaid(iuran),
              child: const Text('Tandai Dibayar'),
            ),
          ),
        ],
      );
    }

    // Hanya tagihan paid yang dapat dibalik melalui ledger.
    if (iuran.status == stLunas) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: () => _unpay(iuran),
          child: const Text('Tandai Belum Dibayar'),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  // Kartu satu tagihan
  Widget iuranCard(IuranData iuran) {
    final overdue = isOverdue(iuran);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: statusColor(iuran.status)
                      .withValues(alpha: 0.12),
                  child: Icon(
                    Icons.person_outline,
                    color: statusColor(iuran.status),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        iuran.residentName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Kamar ${iuran.roomNumber} • Tagihan #${iuran.id}',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                StatusChip(status: iuran.status),
              ],
            ),
            const Divider(height: 24),
            InfoRow(label: 'Jenis Iuran', value: iuran.iuranType),
            InfoRow(label: 'Nominal', value: formatRupiah(iuran.amount)),
            InfoRow(label: 'Jatuh Tempo', value: iuran.dueDate),
            // Keterangan jatuh tempo (fungsi pengingat), merah jika terlambat
            if (iuran.status != stLunas)
              InfoRow(
                label: 'Keterangan',
                value: dueLabel(iuran),
                valueColor: overdue ? Colors.red : null,
              ),
            if (iuran.status == stProses && iuran.submittedAt != null)
              InfoRow(
                label: 'Diajukan',
                value: formatDateTime(iuran.submittedAt!),
              ),
            if (iuran.paymentMethod != null)
              InfoRow(label: 'Metode Bayar', value: iuran.paymentMethod!),
            if (iuran.paidAt != null)
              InfoRow(
                label: 'Tanggal Dibayar',
                value: formatDate(iuran.paidAt!),
              ),
            const SizedBox(height: 8),
            statusActions(iuran),
            // Edit & hapus tagihan
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: 'Tagihan dikelola backend',
                  onPressed: () => showMessage(
                    context,
                    'Nominal dan status tagihan dikelola server. Gunakan alur pembayaran atau pembatalan.',
                  ),
                  icon: const Icon(Icons.lock_outline),
                ),
                IconButton(
                  tooltip: iuran.isBooking
                      ? 'Riwayat booking disimpan untuk analitik'
                      : 'Hapus',
                  onPressed:
                      (iuran.isBooking || iuran.status == stLunas || iuran.status == stProses)
                      ? null
                      : () async {
                          final ok = await confirmAction(
                            context,
                            'Hapus tagihan?',
                            'Tagihan yang belum dibayar akan diarsipkan/dihapus tanpa mengubah transaksi pembayaran.',
                          );
                          if (!ok) return;
                          try {
                            await ApiService.delete('bills/${iuran.id}');
                            await DbSync.refreshAfterWrite();
                            if (mounted) {
                              showMessage(context, 'Tagihan berhasil dihapus.');
                            }
                            if (mounted) setState(() {});
                          } on ApiException catch (error) {
                            if (mounted) showMessage(context, error.message);
                          }
                        },
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppDataScope.watch(context);

    return BillDeadlineBuilder(
      bills: iuranList,
      builder: (context, now) => _list(context, now),
    );
  }

  Widget _list(BuildContext context, DateTime now) {
    final scope = _withinDeadline
        ? iuranList.where((bill) => bill.shownOnDashboard(now))
        : iuranList;
    // Hitungan ringkasan di bagian atas
    final belum = scope.where((i) => i.status == stBelum).length;
    final proses = scope.where((i) => i.status == stProses).length;
    final terlambat = scope.where(isOverdue).length;

    final query = search.text.trim().toLowerCase();
    final data = scope.where((bill) {
      if (filter != 'Semua' && bill.status != filter) return false;
      if (query.startsWith('#')) return '#${bill.id}' == query;
      return bill.residentName.toLowerCase().contains(query) ||
          bill.roomNumber.toLowerCase().contains(query) ||
          bill.id.toString() == query;
    }).toList()..sort(_compareBills);

    return WorkspacePage(
      appBar: AppBar(title: const Text('Iuran & Reminder')),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            sliver: SliverList.list(
              children: [
                if (widget.withinDeadline)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilterChip(
                      label: const Text('Dalam tenggat'),
                      selected: _withinDeadline,
                      onSelected: (value) =>
                          setState(() => _withinDeadline = value),
                    ),
                  ),
                // Ringkasan status tagihan
                Row(
                  children: [
                    Expanded(
                      child: MiniStat(
                        label: 'Belum Bayar',
                        value: '$belum',
                        color: Colors.orange,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: MiniStat(
                        label: 'Konfirmasi',
                        value: '$proses',
                        color: Colors.blue,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: MiniStat(
                        label: 'Terlambat',
                        value: '$terlambat',
                        color: Colors.red,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Cari penghuni, kamar, atau nomor tagihan',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Hapus pencarian',
                            onPressed: () => setState(search.clear),
                            icon: const Icon(Icons.close),
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                // Filter status
                DropdownButtonFormField<String>(
                  initialValue: filter,
                  decoration: const InputDecoration(labelText: 'Filter Status'),
                  items:
                      const ['Semua', stBelum, stProses, stLunas, stKadaluarsa]
                          .map(
                            (s) => DropdownMenuItem(value: s, child: Text(s)),
                          )
                          .toList(),
                  onChanged: (v) => setState(() => filter = v!),
                ),
                const SizedBox(height: 8),
                if (filter == stProses && data.isNotEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('Pengajuan paling awal ditampilkan dahulu.'),
                  ),
                // Reminder massal
                if (!_withinDeadline &&
                    belum > 0 &&
                    query.isEmpty &&
                    (filter == 'Semua' || filter == stBelum))
                  OutlinedButton.icon(
                    onPressed: remindAll,
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: const Text(
                      'Kirim reminder ke semua yang belum bayar',
                    ),
                  ),
                const SizedBox(height: 6),
                if (belum > 0 && (filter == 'Semua' || filter == stBelum))
                  const Text(
                    'Penghuni yang datang membayar langsung: tekan "Tandai Dibayar", otomatis tercatat sebagai pemasukan.',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                const SizedBox(height: 8),
                if (data.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: EmptyState(
                      icon: Icons.receipt_long_outlined,
                      message: query.isNotEmpty
                          ? 'Tidak ada tagihan yang cocok dengan pencarian.'
                          : _withinDeadline
                          ? 'Tidak ada tagihan dalam tenggat untuk status ini.'
                          : filter == stProses
                          ? 'Semua pengajuan pembayaran sudah diperiksa.'
                          : 'Tidak ada tagihan untuk status ini.',
                    ),
                  ),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 84),
            sliver: SliverList.builder(
              itemCount: data.length,
              itemBuilder: (_, index) => iuranCard(data[index]),
            ),
          ),
        ],
      ),
      // Tambah tagihan manual
      floatingActionButton: FloatingActionButton(
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const IuranFormPage()),
          );
          if (mounted) setState(() {});
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
