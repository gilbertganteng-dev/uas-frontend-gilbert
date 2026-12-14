import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../services/db_sync.dart';
import '../../widgets/workspace_page.dart';
import '../../widgets/common_widgets.dart';

class PaymentPage extends StatefulWidget {
  final IuranData iuran;

  /// Optional clock provider for deterministic deadline tests.
  /// Normal app usage falls back to the system clock through package:clock.
  final DateTime Function()? nowProvider;

  /// Optional initial method for deterministic widget tests.
  /// Normal app usage keeps the configured bank/QRIS default.
  final String? initialMethod;

  const PaymentPage({
    super.key,
    required this.iuran,
    this.nowProvider,
    this.initialMethod,
  });
  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  late String method;
  bool _submitting = false;
  XFile? _proof;
  Uint8List? _proofBytes;
  DateTime? _cashAppointment;
  final _meetingNote = TextEditingController();
  final _picker = ImagePicker();

  DateTime get _now => widget.nowProvider?.call() ?? clock.now();

  @override
  void initState() {
    super.initState();
    method = widget.initialMethod ??
        (bankInfo.isNotEmpty && bankNumber.isNotEmpty
            ? 'Transfer Bank'
            : 'QRIS');
  }

  bool get isCash => method == 'Janji Temu Tunai';
  bool get isTransfer => method == 'Transfer Bank';
  IuranData get _bill {
    for (final current in iuranList) { if (current.id == widget.iuran.id) return current; }
    return widget.iuran;
  }

  @override
  void dispose() { _meetingNote.dispose(); super.dispose(); }

  double _breakdownAmount(Map<String, dynamic> breakdown, String key) =>
      double.tryParse((breakdown[key] ?? '0').toString()) ?? 0;

  Widget _pricingBreakdownCard(IuranData bill) {
    final breakdown = bill.pricingBreakdown;
    if (breakdown == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Text(
            'Rincian komponen tidak tersedia untuk tagihan lama. Nominal total tetap mengikuti tagihan yang tersimpan di server.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
          ),
        ),
      );
    }

    final rent = _breakdownAmount(breakdown, 'rent_total');
    final utility = _breakdownAmount(breakdown, 'utility_fee_total');
    final deposit = _breakdownAmount(breakdown, 'deposit_amount');
    final extra = _breakdownAmount(breakdown, 'extra_fee');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Rincian Tagihan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            InfoRow(label: 'Sewa setelah diskon', value: formatRupiah(rent)),
            InfoRow(label: 'Utilitas sesuai durasi', value: formatRupiah(utility)),
            if (deposit > 0) ...[
              const Divider(height: 16),
              InfoRow(label: 'Deposit titipan (sekali bayar)', value: formatRupiah(deposit)),
              const Text(
                'Deposit adalah uang jaminan, bukan pendapatan sewa. Pengembaliannya mengikuti pemeriksaan kamar dan ketentuan kos.',
                style: TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
            if (extra > 0) InfoRow(label: 'Biaya tambahan awal (sekali bayar)', value: formatRupiah(extra)),
            const Divider(height: 20),
            InfoRow(label: 'Total yang harus dibayar', value: formatRupiah(bill.amount), valueColor: primaryGreen),
          ],
        ),
      ),
    );
  }

  void copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    showMessage(context, 'Disalin ke clipboard.');
  }

  Future<void> _pickProof() async {
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1800);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() { _proof = picked; _proofBytes = bytes; });
    } catch (e) { if (mounted) showMessage(context, 'Bukti pembayaran gagal dipilih: $e'); }
  }

  Future<void> _pickCashAppointment() async {
    final now = _now;
    final initial = _cashAppointment ?? DateTime(now.year, now.month, now.day + 1, 10);
    final date = await showDatePicker(context: context, initialDate: initial.isBefore(now) ? now : initial, firstDate: DateTime(now.year, now.month, now.day), lastDate: now.add(const Duration(days: 30)));
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (time == null || !mounted) return;
    final chosen = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (!chosen.isAfter(_now)) { showMessage(context, 'Jadwal tunai harus setelah waktu sekarang.'); return; }
    setState(() => _cashAppointment = chosen);
  }

  Widget _methodPanel() {
    if (method == 'QRIS') {
      return Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(children: [
        Container(width: 210, height: 170, decoration: BoxDecoration(color: const Color(0xfff0f4f1), border: Border.all(color: primaryGreen.withValues(alpha: 0.35)), borderRadius: BorderRadius.circular(18)), child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.qr_code_2_rounded, size: 70, color: primaryGreen), SizedBox(height: 8), Text('QRIS DEMO', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 2, color: primaryGreen)), Text('NON-SCANNABLE', style: TextStyle(fontSize: 10, letterSpacing: 1.2))])),
        const SizedBox(height: 10), const Chip(label: Text('SIMULASI • BUKAN QRIS ASLI')),
        Text('Nominal demonstrasi: ${formatRupiah(_bill.amount)}', style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8), const Text('Gambar ini bukan kode QR pembayaran dan tidak dapat dipindai. Tidak ada uang yang ditransfer atau diterima. Status pengajuan hanya untuk simulasi alur ujian.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
      ])));
    }
    if (isTransfer) {
      return Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [const Icon(Icons.account_balance, color: primaryGreen, size: 30), const SizedBox(width: 10), Expanded(child: Text(bankInfo, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17))), const Chip(label: Text('DEMO'))]),
        const SizedBox(height: 8), const Text('Nomor rekening contoh', style: TextStyle(color: Colors.grey, fontSize: 12)),
        Row(children: [Expanded(child: SelectableText(bankNumber, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 1.2))), IconButton(onPressed: () => copy(bankNumber), icon: const Icon(Icons.copy))]),
        Text('Atas nama: $bankHolder', style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8), const Text('REKENING SIMULASI — nomor ini hanya contoh, bukan rekening tujuan nyata. Unggah gambar bukti demo agar admin dapat melihat alur pemeriksaan.', style: TextStyle(color: Colors.deepOrange, fontSize: 12)),
        const Divider(height: 22),
        const Text('Bukti transfer (gambar)', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (_proofBytes != null) ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.memory(_proofBytes!, height: 180, width: double.infinity, fit: BoxFit.contain)) else Container(height: 100, width: double.infinity, decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(10)), child: const Center(child: Text('Belum ada bukti yang dipilih', style: TextStyle(color: Colors.grey)))),
        const SizedBox(height: 8), OutlinedButton.icon(onPressed: _pickProof, icon: const Icon(Icons.upload_file), label: Text(_proof == null ? 'Pilih bukti pembayaran' : 'Ganti bukti: ${_proof!.name}')),
      ])));
    }
    return Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Row(children: [Icon(Icons.handshake_outlined, color: primaryGreen), SizedBox(width: 8), Text('Pembayaran Tunai dengan Janji Temu', style: TextStyle(fontWeight: FontWeight.bold))]),
      const SizedBox(height: 8), const Text('Pilih tanggal dan waktu untuk datang ke lokasi kos dan bertemu pengelola. Tagihan belum dianggap lunas sampai admin menerima uang dan mengonfirmasi.'),
      const SizedBox(height: 10),
      OutlinedButton.icon(onPressed: _pickCashAppointment, icon: const Icon(Icons.calendar_month), label: Text(_cashAppointment == null ? 'Pilih jadwal pertemuan' : formatDateTime(_cashAppointment!))),
      TextField(controller: _meetingNote, maxLength: 500, maxLines: 2, decoration: const InputDecoration(labelText: 'Catatan pertemuan (opsional)', hintText: 'Contoh: saya datang bersama orang tua')),
      if (kosAddress.isNotEmpty) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.location_on_outlined), title: Text(kosLocationName), subtitle: Text(kosAddress), onTap: () => openKosMap(context)),
      if (ownerPhone.isNotEmpty) TextButton.icon(onPressed: () => openWhatsApp(context, message: 'Halo, saya ingin membuat janji temu tunai untuk tagihan #${_bill.id}.'), icon: const Icon(Icons.chat), label: const Text('Konfirmasi jadwal lewat WhatsApp')),
    ])));
  }

  Future<void> submit() async {
    if (_submitting) return;
    var bill = _bill;
    if (!bill.canSubmitPayment(_now)) {
      if (mounted) {
        setState(() {});
        showMessage(context, 'Batas pembayaran booking telah berakhir.');
      }
      return;
    }
    if (isTransfer && _proofBytes == null) { showMessage(context, 'Pilih gambar bukti transfer terlebih dahulu.'); return; }
    if (isCash && _cashAppointment == null) { showMessage(context, 'Tentukan jadwal bertemu pengelola terlebih dahulu.'); return; }
    final simulationText = method == 'QRIS' || isTransfer
      ? 'Perhatian: metode ini hanya simulasi. Tidak ada QR atau rekening sungguhan. Admin hanya memeriksa alur bukti demo.'
      : 'Anda akan mengajukan janji temu tunai di lokasi kos. Tagihan tidak lunas sampai uang diterima langsung dan admin mengonfirmasi.';
    final ok = await confirmAction(context, isCash ? 'Ajukan janji temu tunai?' : 'Kirim pengajuan pembayaran?', '${formatRupiah(bill.amount)}\n$simulationText');
    if (!ok || !mounted) return;

    // Tenggat booking dapat habis saat dialog konfirmasi masih terbuka.
    // Ambil ulang tagihan terbaru dan periksa lagi sebelum mengirim request.
    bill = _bill;
    if (!bill.canSubmitPayment(_now)) {
      setState(() {});
      showMessage(context, 'Batas pembayaran booking telah berakhir.');
      return;
    }

    setState(() => _submitting = true);
    try {
      final methodCode = isCash ? 'cash' : (isTransfer ? 'bank_transfer' : 'ewallet');
      if (isTransfer) {
        await ApiService.postMultipart('bills/${bill.id}/payments', fields: {'payment_method': methodCode}, fileBytes: _proofBytes, fileField: 'proof', filename: _proof?.name ?? 'bukti-demo.jpg');
      } else {
        await ApiService.post('bills/${bill.id}/payments', {
          'payment_method': methodCode,
          if (isCash) 'scheduled_at': _cashAppointment!.toIso8601String(),
          if (isCash && _meetingNote.text.trim().isNotEmpty) 'meeting_note': _meetingNote.text.trim(),
        });
      }
      await DbSync.refreshAfterWrite();
      if (!mounted) return;
      showMessage(context, isCash ? 'Janji temu berhasil diajukan. Menunggu konfirmasi pengelola.' : 'Pengajuan simulasi berhasil dikirim. Menunggu pemeriksaan admin.');
      Navigator.pop(context);
    } on ApiException catch (e) { if (mounted) showMessage(context, e.message); }
    finally { if (mounted) setState(() => _submitting = false); }
  }

  @override
  Widget build(BuildContext context) {
    AppDataScope.watch(context);
    final bill = _bill;
    final canSubmit = bill.canSubmitPayment(_now);

    return WorkspacePage(
      maxWidth: 640,
      appBar: AppBar(title: const Text('Pembayaran Iuran')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Text(
                    'Total Tagihan',
                    style: TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatRupiah(bill.amount),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: primaryGreen,
                    ),
                  ),
                  Text('${bill.iuranType} • Kamar ${bill.roomNumber}'),
                  const SizedBox(height: 4),
                  const Text(
                    'MODE SIMULASI — tidak ada pembayaran sungguhan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.deepOrange,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
          _pricingBreakdownCard(bill),
          if (bill.isBooking &&
              canSubmit &&
              bill.bookingPaymentDeadline != null &&
              bill.bookingDeadline != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.timer_outlined, color: Colors.deepOrange),
                title: const Text('Batas pembayaran booking'),
                subtitle: Text(
                  'Pembayaran awal sampai ${formatDateTime(bill.bookingPaymentDeadline!.toLocal())}. '
                  'Masa tenggang 6 jam berakhir ${formatDateTime(bill.bookingDeadline!.toLocal())}. '
                  'Pengajuan yang sudah dikirim akan tetap menahan kamar sampai admin memberi keputusan.',
                ),
              ),
            ),
          if (!canSubmit)
            Card(
              child: ListTile(
                leading: const Icon(Icons.info_outline),
                title: Text(
                  bill.status == stBelum || bill.status == stKadaluarsa
                      ? 'Batas pembayaran telah berakhir.'
                      : bill.status,
                ),
                subtitle: const Text('Lihat rincian di Iuran Saya.'),
              ),
            )
          else ...[
            const SizedBox(height: 12),
            const Text(
              'Pilih Metode Pembayaran',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ['QRIS', 'Transfer Bank', 'Janji Temu Tunai']
                  .map(
                    (m) => ChoiceChip(
                      label: Text(m),
                      selected: method == m,
                      onSelected: (_) => setState(() => method = m),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
            _methodPanel(),
            const SizedBox(height: 18),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                onPressed: _submitting ? null : submit,
                icon: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_outlined),
                label: Text(
                  _submitting
                      ? 'Mengirim...'
                      : (isCash
                          ? 'AJUKAN JADWAL TUNAI'
                          : 'KIRIM PENGAJUAN SIMULASI'),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'QRIS dan rekening bank hanyalah data demo. Penghuni tidak '
              'mengirim uang melalui aplikasi ini. Pembayaran tunai '
              'memerlukan pertemuan langsung dan konfirmasi admin.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
