import '../../widgets/workspace_page.dart';
// ============================================================
// BOOKING (listrik & air sudah masuk di total)
// ============================================================

import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import '../../models/models.dart';
import '../../widgets/widgets.dart';
import '../../services/api_service.dart';
import '../../services/db_sync.dart';

class BookingPage extends StatefulWidget {
  final Room room; // kamar yang dipesan
  final UserAccount user; // penghuni yang memesan

  const BookingPage({super.key, required this.room, required this.user});

  @override
  State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  DateTime start = today; // tanggal masuk
  int months = 1; // durasi sewa (bulan)
  final voucherC = TextEditingController();
  String appliedVoucher = ''; // kode voucher yang sah
  Map<String, dynamic>? _serverQuote;
  bool _quoteLoading = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _refreshQuote();
  }

  int _quoteRequest = 0;
  String? _quoteError;

  @override
  void dispose() {
    voucherC.dispose();
    super.dispose();
  }

  String amount(String key) =>
      formatRupiah(double.parse(_serverQuote![key].toString()));

  Future<void> _refreshQuote() async {
    final request = ++_quoteRequest;
    setState(() {
      _quoteLoading = true;
      _serverQuote = null;
      _quoteError = null;
    });
    try {
      final response = await ApiService.post('pricing/quote', {
        'room_type_id':
            widget.room.roomTypeId ?? roomTypes[widget.room.typeIndex].id,
        'months': months,
        if (appliedVoucher.isNotEmpty) 'voucher_code': appliedVoucher,
      });
      final quote = response['data'];
      if (quote is! Map ||
          [
            'total',
            'rent_total',
            'rent_after_room_discount',
            'utility_fee_total',
          ].any((key) => double.tryParse(quote[key].toString()) == null)) {
        throw const ApiException('Rincian harga belum tersedia.');
      }
      if (mounted && request == _quoteRequest) {
        setState(() => _serverQuote = Map<String, dynamic>.from(quote));
      }
    } on ApiException catch (error) {
      if (mounted && request == _quoteRequest) {
        setState(() => _quoteError = error.message);
      }
    } finally {
      if (mounted && request == _quoteRequest) {
        setState(() => _quoteLoading = false);
      }
    }
  }

  Future<void> applyVoucher() async {
    final code = voucherC.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() => appliedVoucher = '');
      await _refreshQuote();
      return;
    }
    setState(() => appliedVoucher = code);
    await _refreshQuote();
    if (mounted && appliedVoucher == code && _serverQuote != null) {
      showMessage(context, 'Voucher $code berhasil divalidasi server.');
    }
  }

  // Memilih tanggal masuk
  Future<void> pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: start,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (mounted && picked != null) setState(() => start = picked);
  }

  // Booking dibuat oleh server; harga final tidak pernah diterima dari Flutter.
  Future<void> confirm() async {
    if (_serverQuote == null || _submitting || _quoteLoading) return;
    final room = widget.room;
    if (room.id == null) {
      showMessage(
        context,
        'ID kamar dari server tidak tersedia. Muat ulang daftar kamar.',
      );
      return;
    }
    if (roomOf(widget.user) != null) {
      showMessage(context, 'Anda sudah memiliki kamar atau booking aktif.');
      return;
    }
    if (room.status != 'Kosong') {
      showMessage(context, 'Maaf, kamar ini sudah tidak tersedia.');
      return;
    }

    setState(() => _submitting = true);
    try {
      await ApiService.post('bookings', {
        'room_id': room.id,
        'expected_total': _serverQuote!['total'],
        'months': months,
        'check_in':
            '${start.year.toString().padLeft(4, '0')}-${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}',
        if (appliedVoucher.isNotEmpty) 'voucher_code': appliedVoucher,
      });
      await DbSync.refreshAfterWrite();
      if (!mounted) return;
      showMessage(
        context,
        'Booking berhasil. Selesaikan pembayaran awal dalam 24 jam. Setelah itu tersedia masa tenggang 6 jam. Jika belum ada pengajuan pembayaran sampai total 30 jam, booking kedaluwarsa dan kamar tersedia kembali.',
      );
      Navigator.pop(context);
    } on ApiException catch (error) {
      if (mounted) {
        showMessage(context, error.message);
        if (error.statusCode == 409) await _refreshQuote();
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppDataScope.watch(context);
    final room = widget.room;

    return WorkspacePage(
      maxWidth: 640,
      appBar: AppBar(title: Text('Booking Kamar ${room.number}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          RoomCard(room: room),
          const SizedBox(height: 8),
          // Pilih tanggal masuk
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.calendar_today_outlined,
                color: primaryGreen,
              ),
              title: const Text('Tanggal Masuk'),
              subtitle: Text(formatDate(start)),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: pickDate,
            ),
          ),
          const SizedBox(height: 8),
          // Pilih durasi sewa
          DropdownButtonFormField<int>(
            initialValue: months,
            decoration: const InputDecoration(
              labelText: 'Durasi Sewa',
              prefixIcon: Icon(Icons.timelapse_outlined),
            ),
            items: const [1, 3, 6, 12]
                .map((m) => DropdownMenuItem(value: m, child: Text('$m bulan')))
                .toList(),
            onChanged: (v) {
              if (v != null) {
                setState(() => months = v);
                _refreshQuote();
              }
            },
          ),
          const SizedBox(height: 12),
          // Input voucher
          TextField(
            controller: voucherC,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: 'Kode Voucher (opsional)',
              hintText: 'Masukkan kode voucher',
              prefixIcon: const Icon(Icons.confirmation_number_outlined),
              suffixIcon: TextButton(
                onPressed: applyVoucher,
                child: const Text('Pakai'),
              ),
            ),
          ),
          const SizedBox(height: 8),
          // Rincian biaya
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  InfoRow(label: 'Durasi sewa', value: '$months bulan'),
                  InfoRow(
                    label: 'Tanggal checkout',
                    value: formatDate(addMonths(start, months)),
                  ),
                  if (_quoteLoading)
                    const LinearProgressIndicator(
                      semanticsLabel: 'Menghitung harga',
                    )
                  else if (_quoteError != null) ...[
                    Text(
                      _quoteError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _refreshQuote,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Hitung ulang'),
                    ),
                  ] else if (_serverQuote != null) ...[
                    InfoRow(
                      label: 'Subtotal sewa',
                      value: amount('rent_after_room_discount'),
                    ),
                    InfoRow(
                      label: 'Diskon durasi',
                      value: "${_serverQuote!['duration_discount_percent']}%",
                    ),
                    InfoRow(
                      label: 'Diskon voucher',
                      value: "${_serverQuote!['voucher_discount_percent']}%",
                    ),
                    InfoRow(
                      label: 'Sewa setelah diskon',
                      value: amount('rent_total'),
                    ),
                    if (double.tryParse(_serverQuote!['electricity_fee_monthly'].toString()) != 0 || double.tryParse(_serverQuote!['water_fee_monthly'].toString()) != 0) ...[
                      InfoRow(label: 'Listrik per bulan', value: amount('electricity_fee_monthly')),
                      InfoRow(label: 'Air per bulan', value: amount('water_fee_monthly')),
                    ] else
                      InfoRow(label: 'Utilitas umum per bulan', value: amount('utility_fee_monthly')),
                    InfoRow(label: 'Total utilitas sesuai durasi', value: amount('utility_fee_total')),
                    InfoRow(
                      label: 'Deposit titipan (sekali bayar)',
                      value: amount('deposit_amount'),
                    ),
                    InfoRow(
                      label: 'Biaya tambahan awal (sekali bayar)',
                      value: amount('extra_fee'),
                    ),
                    const Divider(),
                    InfoRow(label: 'Total pembayaran', value: amount('total')),
                  ],
                  const SizedBox(height: 6),
                  const Text(
                    'Listrik & air sudah termasuk dalam tagihan (tarif tetap), jadi tidak perlu input meter. '
                    'Pembayaran awal harus lunas 100% (tidak bisa dicicil) dalam 24 jam. '
                    'Setelah itu tersedia masa tenggang 6 jam (total 30 jam). Kamar baru aktif setelah pembayaran dikonfirmasi pemilik kos. Pengajuan yang sudah masuk akan menahan kamar sampai admin memutuskan. Deposit merupakan uang titipan dan bukan pendapatan sewa; deposit tidak ditagihkan ulang pada tagihan bulanan atau perpanjangan.',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: (_submitting || _quoteLoading || _serverQuote == null)
                  ? null
                  : confirm,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryGreen,
                foregroundColor: Colors.white,
              ),
              child: Text(_submitting ? 'Memproses...' : 'KONFIRMASI BOOKING'),
            ),
          ),
        ],
      ),
    );
  }
}
