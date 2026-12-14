import '../../widgets/workspace_page.dart';
// ============================================================
// DAFTAR TRANSAKSI (admin)
// - Pemasukan iuran tercatat otomatis dari menu Iuran.
// - Bagian "Pengeluaran Rutin" = checklist biaya bulanan pemilik (listrik, air, wifi, penjaga).
// - Tombol + dipakai untuk mencatat pengeluaran lain (lampu, perbaikan, dll).
// ============================================================

import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import '../../models/models.dart';
import '../../widgets/widgets.dart';
import '../../services/api_service.dart';
import '../../services/db_sync.dart';
import '../pages.dart';

class TransactionPage extends StatefulWidget {
  const TransactionPage({super.key});

  @override
  State<TransactionPage> createState() => _TransactionPageState();
}

class _TransactionPageState extends State<TransactionPage> {
  String filter = 'Semua';
  final Set<int> _busyIds = <int>{};

  // Membuka form tambah transaksi (bisa dengan kategori yang sudah terpilih) lalu segarkan halaman
  Future<void> _openForm({String type = 'Pengeluaran', String? category}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => AddTransactionPage(type: type, category: category)),
    );
    if (mounted) setState(() {});
  }

  // Checklist pengeluaran rutin bulan ini: centang hijau jika sudah dicatat, tombol "Catat" jika belum
  Widget _routineCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pengeluaran Rutin • ${monthLabel(today)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            const Text('Biaya bulanan yang dibayar pemilik kos. Catat agar tidak terlewat.', style: TextStyle(color: Colors.grey, fontSize: 12)),
            const SizedBox(height: 6),
            ...routineExpenseCategories.map((cat) {
              // Sudah dicatat jika ada transaksi pengeluaran kategori ini di bulan berjalan
              final done = transactions.any((t) => t.type == 'Pengeluaran' && t.category == cat && transactionInMonth(t, today));
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(done ? Icons.check_circle : Icons.radio_button_unchecked, color: done ? Colors.green : Colors.grey),
                title: Text(cat),
                trailing: done
                    ? const Pill(text: 'Sudah dicatat', color: Colors.green)
                    : TextButton(onPressed: () => _openForm(category: cat), child: const Text('Catat')),
              );
            }),
          ],
        ),
      ),
    );
  }

  // Kartu satu transaksi lengkap dengan tombol edit & hapus
  Widget _transactionCard(TransactionData transaction) {
    final manual = transaction.billId == null;
    return Card(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ListTile(leading: CircleAvatar(backgroundColor: lightGreen, child: Icon(
        transaction.type == 'Pemasukan' ? Icons.south_west : Icons.north_east, color: primaryGreen)),
        title: Text(transaction.description), subtitle: Text('${transaction.date} • ${transaction.categoryLabel}')),
      Padding(padding: const EdgeInsets.fromLTRB(18, 0, 12, 8), child: Wrap(alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(formatRupiah(transaction.amount), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
          if (manual) PopupMenuButton<String>(tooltip: 'Kelola transaksi', enabled: !_busyIds.contains(transaction.id),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit transaksi')),
              PopupMenuItem(value: 'archive', child: Text('Arsipkan transaksi'))],
            onSelected: (action) async {
              if (action == 'edit') {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => AddTransactionPage(transaction: transaction)));
                if (mounted) setState(() {});
                return;
              }
                        final ok = await confirmAction(context, 'Arsipkan transaksi?', 'Transaksi manual akan diarsipkan dan tercatat di audit.');
                        if (!ok || !mounted) return;
                        setState(() => _busyIds.add(transaction.id));
                        try {
                          await ApiService.delete('transactions/${transaction.id}');
                          await DbSync.refreshAfterWrite();
                          if (mounted) showMessage(context, 'Transaksi berhasil diarsipkan.');
                        } on ApiException catch (error) {
                          if (mounted) showMessage(context, error.message);
                        } catch (_) {
                          if (mounted) showMessage(context, 'Tidak dapat menghapus transaksi. Periksa koneksi server.');
                        } finally {
                          if (mounted) setState(() => _busyIds.remove(transaction.id));
                        }
            })
          else const Pill(text: 'Dari tagihan', color: primaryGreen),
        ])),
    ]));
  }

  @override
  Widget build(BuildContext context) {
    AppDataScope.watch(context);
    // Filter + urut dari yang terbaru
    final List<TransactionData> data = (filter == 'Semua'
        ? List<TransactionData>.from(transactions)
        : transactions.where((item) => item.type == filter).toList());

    return WorkspacePage(
      appBar: AppBar(title: const Text('Daftar Transaksi')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          // Filter jenis transaksi
          DropdownButtonFormField<String>(
            initialValue: filter,
            decoration: const InputDecoration(labelText: 'Filter Transaksi'),
            items: const [
              DropdownMenuItem(value: 'Semua', child: Text('Semua Transaksi')),
              DropdownMenuItem(value: 'Pemasukan', child: Text('Pemasukan')),
              DropdownMenuItem(value: 'Pengeluaran', child: Text('Pengeluaran')),
            ],
            onChanged: (value) => setState(() => filter = value!),
          ),
          const SizedBox(height: 8),
          // Checklist pengeluaran rutin bulan ini
          _routineCard(),
          // Info cara kerja pencatatan
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'Pembayaran penghuni (termasuk tunai) tercatat otomatis lewat menu Iuran & Reminder. '
              'Gunakan tombol + untuk pengeluaran lain (lampu, perbaikan, dll) atau pemasukan ganti rugi dari penghuni.',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ),
          // Daftar transaksi
          if (data.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 30),
              child: EmptyState(icon: Icons.receipt_long, message: 'Belum ada transaksi.'),
            )
          else
            ...data.map(_transactionCard),
        ],
      ),
      // Tombol + : catat transaksi baru (default pengeluaran)
      floatingActionButton: FloatingActionButton(
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
        onPressed: () => _openForm(),
        child: const Icon(Icons.add),
      ),
    );
  }
}
