import '../../widgets/workspace_page.dart';
import '../../widgets/bill_deadline_builder.dart';

// Iuran aktif dan riwayat pembayaran penghuni.
import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import '../../models/models.dart';
import '../../widgets/widgets.dart';
import '../pages.dart';
import '../../services/api_service.dart';
import '../../services/db_sync.dart';

class MyIuranPage extends StatefulWidget {
  final UserAccount user;
  final int initialTab;

  const MyIuranPage({super.key, required this.user, this.initialTab = 0});

  @override
  State<MyIuranPage> createState() => _MyIuranPageState();
}

class _MyIuranPageState extends State<MyIuranPage> {
  bool _requestingExtension = false;

  Future<void> _requestExtension() async {
    final months = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        var selectedMonths = 1;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Ajukan perpanjangan'),
            content: DropdownButtonFormField<int>(
              initialValue: selectedMonths,
              decoration: const InputDecoration(
                labelText: 'Durasi perpanjangan',
              ),
              items: List.generate(24, (index) => index + 1)
                  .map(
                    (value) => DropdownMenuItem(
                      value: value,
                      child: Text('$value bulan'),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setDialogState(() => selectedMonths = value);
              },
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, selectedMonths),
                child: const Text('Buat tagihan'),
              ),
            ],
          ),
        );
      },
    );
    if (months == null || months < 1 || !mounted) return;

    setState(() => _requestingExtension = true);
    try {
      await ApiService.post('bills/extensions', {'months': months});
      await DbSync.refreshAfterWrite();
      if (mounted) {
        setState(() {});
        showMessage(
          context,
          'Tagihan perpanjangan dibuat. Masa sewa bertambah setelah pembayaran dikonfirmasi.',
        );
      }
    } on ApiException catch (error) {
      if (mounted) showMessage(context, error.message);
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Permintaan perpanjangan gagal. Periksa koneksi server.',
        );
      }
    } finally {
      if (mounted) setState(() => _requestingExtension = false);
    }
  }

  Widget _billCard(IuranData bill, DateTime now) {
    final overdue = isOverdue(bill);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Kamar ${bill.roomNumber}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                StatusChip(status: bill.status),
              ],
            ),
            const Divider(height: 24),
            InfoRow(label: 'Jenis tagihan', value: bill.iuranType),
            InfoRow(label: 'Nominal', value: formatRupiah(bill.amount)),
            InfoRow(label: 'Jatuh tempo', value: bill.dueDate),
            if (bill.isBooking && bill.bookingPaymentDeadline != null && bill.status == stBelum)
              InfoRow(
                label: 'Batas pembayaran awal (24 jam)',
                value: formatDateTime(bill.bookingPaymentDeadline!),
              ),
            if (bill.isBooking && bill.bookingDeadline != null && bill.status == stBelum)
              InfoRow(
                label: 'Batas akhir booking (30 jam)',
                value: formatDateTime(bill.bookingDeadline!),
              ),
            if (bill.isBooking &&
                bill.status == stBelum &&
                bill.bookingPaymentDeadline != null &&
                bill.bookingDeadline != null &&
                !now.isBefore(bill.bookingPaymentDeadline!) &&
                now.isBefore(bill.bookingDeadline!))
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Masa tenggang 6 jam sedang berjalan. Pembayaran atau pengajuan harus dikirim sebelum batas akhir booking.',
                  style: TextStyle(color: Colors.deepOrange, fontWeight: FontWeight.w600),
                ),
              ),
            if (bill.paymentMethod != null)
              InfoRow(label: 'Metode bayar', value: bill.paymentMethod!),
            if (overdue && bill.status == stBelum)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Tagihan ini sudah melewati tanggal jatuh tempo.',
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            PaymentSteps(status: bill.status),
            if (bill.canSubmitPayment(now)) ...[
              if (bill.rejectNote != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'Pembayaran sebelumnya ditolak: ${bill.rejectNote}',
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PaymentPage(iuran: bill),
                      ),
                    );
                    if (mounted) await DbSync.refreshAfterWrite();
                    if (mounted) setState(() {});
                  },
                  icon: const Icon(Icons.payment),
                  label: const Text('Bayar sekarang'),
                ),
              ),
            ] else if (bill.status == stBelum && bill.bookingDeadline != null)
              const Text('Batas akhir booking 30 jam telah berakhir. Kamar akan dilepas oleh sistem otomatis.')
            else if (bill.status == stProses)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text(
                  'Pembayaran sedang diperiksa oleh pengelola.',
                  style: TextStyle(color: Colors.blue),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _pendingTab(List<IuranData> pending, DateTime now) {
    final canExtend =
        roomOf(widget.user)?.status == 'Terisi' && pending.isEmpty;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (canExtend) ...[
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _requestingExtension ? null : _requestExtension,
              icon: const Icon(Icons.update),
              label: Text(
                _requestingExtension
                    ? 'Mengajukan...'
                    : 'Ajukan perpanjangan sewa',
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        const Text(
          'Tagihan aktif',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        if (pending.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline, color: Colors.green),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text('Tidak ada tagihan yang perlu dibayar.'),
                  ),
                ],
              ),
            ),
          )
        else
          ...pending.map((bill) => _billCard(bill, now)),
      ],
    );
  }

  Widget _historyTab(List<IuranData> paid) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Riwayat tagihan',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        if (paid.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text(
                'Belum ada riwayat tagihan.',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          )
        else
          ...paid.map(
            (bill) => bill.status == stKadaluarsa
                ? Card(
                    child: ListTile(
                      leading: const Icon(Icons.event_busy_outlined),
                      title: Text('Booking kamar ${bill.roomNumber}'),
                      subtitle: const Text('Kedaluwarsa'),
                      trailing: Text(formatRupiah(bill.amount)),
                    ),
                  )
                : Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: Colors.green.withValues(alpha: 0.12),
                        child: const Icon(Icons.check, color: Colors.green),
                      ),
                      title: Text(
                        '${bill.iuranType} • Kamar ${bill.roomNumber}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'Dibayar ${bill.paidAt == null ? '-' : formatDate(bill.paidAt!)}${bill.paymentMethod != null ? ' • ${bill.paymentMethod}' : ''}',
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatRupiah(bill.amount),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 4),
                          InkWell(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    InvoicePage(user: widget.user, iuran: bill),
                              ),
                            ),
                            child: const Text(
                              'Invoice',
                              style: TextStyle(
                                fontSize: 12,
                                color: primaryGreen,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    AppDataScope.watch(context);
    final all = iuranFor(widget.user)..sort((a, b) => b.id.compareTo(a.id));
    final pending = all.where((bill) => bill.outstanding).toList();
    final paid = all.where((bill) => !bill.outstanding).toList();

    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTab.clamp(0, 1).toInt(),
      child: WorkspacePage(
        appBar: AppBar(
          title: const Text('Iuran & Riwayat'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.receipt_long_outlined), text: 'Iuran saya'),
              Tab(icon: Icon(Icons.history), text: 'Riwayat saya'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            BillDeadlineBuilder(
              bills: pending,
              builder: (context, now) => _pendingTab(pending, now),
            ),
            _historyTab(paid),
          ],
        ),
      ),
    );
  }
}
