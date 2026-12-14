import '../../widgets/workspace_page.dart';
// Admin memeriksa pembayaran yang dinyatakan penghuni, lalu mengonfirmasi atau menolaknya.
// Tidak ada bukti unggahan: cocokkan nominal & metode dengan mutasi rekening / e-wallet / uang tunai.

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../services/db_sync.dart';
import '../../widgets/widgets.dart';

class PaymentReviewPage extends StatefulWidget {
  final IuranData iuran;

  const PaymentReviewPage({super.key, required this.iuran});

  @override
  State<PaymentReviewPage> createState() => _PaymentReviewPageState();
}

class _PaymentReviewPageState extends State<PaymentReviewPage> {
  bool _working = false;
  Future<Uint8List>? _proofFuture;

  @override
  void initState() {
    super.initState();
    if (widget.iuran.hasPaymentProof) {
      _proofFuture = ApiService.getBytes('bills/${widget.iuran.id}/proof');
    }
  }

  Future<void> reject() async {
    var reason = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tolak Pembayaran'),
        content: TextField(
          onChanged: (value) => reason = value.trim(),
          minLines: 1,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Alasan penolakan'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tolak'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (reason.isEmpty) {
      if (mounted) showMessage(context, 'Alasan penolakan wajib diisi.');
      return;
    }

    setState(() => _working = true);
    try {
      await ApiService.post('bills/${widget.iuran.id}/reject', {
        'reason': reason,
      });
      await DbSync.refreshAfterWrite();
      if (!mounted) return;
      showMessage(
        context,
        'Pembayaran ditolak. Penghuni dapat mengajukan pembayaran lagi.',
      );
      Navigator.pop(context);
    } on ApiException catch (error) {
      if (mounted) showMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> confirmPayment() async {
    final confirmed = await confirmAction(
      context,
      'Konfirmasi pembayaran?',
      'Pastikan pembayaran sudah benar-benar diterima sebelum menandai tagihan lunas.',
    );
    if (!confirmed || !mounted) return;

    setState(() => _working = true);
    try {
      await ApiService.post(
        'bills/${widget.iuran.id}/confirm',
        const <String, dynamic>{},
      );
      await DbSync.refreshAfterWrite();
      if (!mounted) return;
      showMessage(
        context,
        'Pembayaran ${widget.iuran.residentName} dikonfirmasi.',
      );
      Navigator.pop(context);
    } on ApiException catch (error) {
      if (mounted) showMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bill = widget.iuran;
    return WorkspacePage(
      maxWidth: 640,
      appBar: AppBar(title: const Text('Periksa Pembayaran')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  InfoRow(label: 'Nomor tagihan', value: '#${bill.id}'),
                  if (bill.submittedAt != null)
                    InfoRow(
                      label: 'Diajukan',
                      value: formatDateTime(bill.submittedAt!),
                    ),
                  InfoRow(label: 'Penghuni', value: bill.residentName),
                  InfoRow(label: 'Kamar', value: bill.roomNumber),
                  InfoRow(label: 'Jenis tagihan', value: bill.iuranType),
                  InfoRow(
                    label: 'Nominal tagihan',
                    value: formatRupiah(bill.amount),
                  ),
                  InfoRow(label: 'Metode', value: bill.paymentMethod ?? '-'),
                  if (bill.cashAppointmentAt != null) InfoRow(label: 'Janji temu tunai', value: formatDateTime(bill.cashAppointmentAt!)),
                  if ((bill.cashAppointmentNote ?? '').isNotEmpty) InfoRow(label: 'Catatan pertemuan', value: bill.cashAppointmentNote!),
                  InfoRow(label: 'Jatuh tempo', value: bill.dueDate),
                ],
              ),
            ),
          ),
          if (bill.hasPaymentProof) ...[
            const SizedBox(height: 8),
            Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Bukti transfer yang diunggah penghuni', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              FutureBuilder<Uint8List>(future: _proofFuture!, builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const SizedBox(height: 130, child: Center(child: CircularProgressIndicator()));
                if (snapshot.hasError || !snapshot.hasData) return const ListTile(leading: Icon(Icons.image_not_supported_outlined), title: Text('Bukti belum dapat dibuka.'), subtitle: Text('Periksa izin akses atau koneksi server.'));
                return ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.memory(snapshot.data!, width: double.infinity, height: 260, fit: BoxFit.contain));
              }),
              const SizedBox(height: 8),
              const Text('Gambar ini hanya lampiran yang diunggah pengguna. Periksa nominal, tanggal, nama pengirim, dan referensi transaksi secara terpisah. Gambar saja tidak membuktikan dana telah diterima.', style: TextStyle(color: Colors.deepOrange, fontSize: 12)),
            ]))),
          ],
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, color: Colors.blue),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    bill.paymentMethod?.startsWith('Tunai') == true
                        ? 'Jangan konfirmasi sebelum bertemu pada jadwal yang disepakati dan menerima uang ${formatRupiah(bill.amount)} secara langsung.'
                        : 'Mode demo: lampiran tidak membuktikan transfer asli. Cocokkan catatan pembayaran di luar aplikasi sebelum konfirmasi; untuk pengujian skripsi, jelaskan bahwa status ini simulasi.',
                    style: const TextStyle(color: Colors.black54),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _working ? null : reject,
                  icon: const Icon(Icons.close, color: Colors.red),
                  label: const Text('Tolak'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _working ? null : confirmPayment,
                  icon: const Icon(Icons.check_circle_outline),
                  label: Text(_working ? 'Memproses...' : 'Konfirmasi'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
