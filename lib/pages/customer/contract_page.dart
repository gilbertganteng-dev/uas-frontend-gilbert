import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import '../../models/models.dart';
import '../../widgets/workspace_page.dart';
import '../../widgets/widgets.dart';

class ContractPage extends StatefulWidget {
  final UserAccount user;
  final Room room;
  const ContractPage({super.key, required this.user, required this.room});
  @override
  State<ContractPage> createState() => _ContractPageState();
}

class _ContractPageState extends State<ContractPage> {
  bool _creating = false;

  Future<void> _export() async {
    if (_creating) return;
    setState(() => _creating = true);
    try {
      final type = widget.room.typeIndex >= 0 && widget.room.typeIndex < roomTypes.length ? roomTypes[widget.room.typeIndex] : null;
      final pdf = pw.Document();
      pdf.addPage(pw.MultiPage(pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.all(38), build: (context) => [
        pw.Center(child: pw.Text('DRAFT • PERJANJIAN SEWA KAMAR KOS', style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold))),
        pw.SizedBox(height: 6),
        pw.Center(child: pw.Text(kosLocationName, style: const pw.TextStyle(fontSize: 12))),
        pw.SizedBox(height: 18),
        pw.Text('Dokumen contoh untuk membantu pencatatan kesepakatan sewa. Lengkapi identitas, tanggal, nominal, dan ketentuan bersama pengelola sebelum ditandatangani.'),
        pw.SizedBox(height: 18),
        pw.Text('1. PARA PIHAK', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        pw.Text('Pengelola: ${kosLocationName.isEmpty ? 'Pengelola Kos' : kosLocationName}'),
        pw.Text('Alamat: ${kosAddress.isEmpty ? '(belum diatur)' : kosAddress}'),
        pw.Text('Penyewa: ${widget.user.name}'),
        pw.Text('Username: ${widget.user.username}'),
        pw.SizedBox(height: 12),
        pw.Text('2. OBJEK SEWA', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        pw.Text('Nomor kamar: ${widget.room.number}'),
        pw.Text('Tipe kamar: ${type?.name ?? 'Tidak tersedia'}'),
        pw.Text('Fasilitas: ${type?.facilities.join(', ') ?? '-'}'),
        pw.SizedBox(height: 12),
        pw.Text('3. PERIODE SEWA', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        pw.Text('Tanggal mulai: ${widget.room.checkIn == null ? '(isi saat disepakati)' : formatDate(widget.room.checkIn!)}'),
        pw.Text('Tanggal selesai: ${widget.room.checkOut == null ? '(isi saat disepakati)' : formatDate(widget.room.checkOut!)}'),
        pw.SizedBox(height: 12),
        pw.Text('4. BIAYA DAN PEMBAYARAN', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        pw.Text('Harga sewa per bulan: ${type == null ? '(isi)' : formatRupiah(type.finalPrice)}'),
        pw.Text('Estimasi utilitas per bulan: ${type == null ? '(isi)' : formatRupiah(type.monthlyUtilities(utilityFee))}'),
        pw.Text('Deposit: ${type == null ? '(isi)' : formatRupiah(type.depositAmount)}'),
        pw.Text('Biaya tambahan: ${type == null ? '(isi)' : formatRupiah(type.extraFee)}'),
        pw.SizedBox(height: 12),
        pw.Text('5. KETENTUAN', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        pw.Text('• Penyewa menjaga kebersihan, keamanan, dan fasilitas kamar serta area bersama.'),
        pw.Text('• Kerusakan atau gangguan fasilitas dilaporkan kepada pengelola melalui aplikasi.'),
        pw.Text('• Pembayaran dan tanggal jatuh tempo mengikuti tagihan resmi yang tercatat pada sistem.'),
        pw.Text('• Deposit, pengembalian deposit, denda, dan aturan khusus harus disepakati tertulis oleh para pihak.'),
        pw.Text('• Perubahan ketentuan sewa perlu disetujui kedua belah pihak.'),
        pw.SizedBox(height: 24),
        pw.Text('Dokumen ini adalah DRAFT yang dibuat sistem, bukan nasihat hukum atau kontrak final yang otomatis sah. Periksa dan sesuaikan ketentuan setempat sebelum digunakan.' , style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
        pw.SizedBox(height: 32),
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [pw.Expanded(child: pw.Column(children: [pw.Text('Pengelola'), pw.SizedBox(height: 60), pw.Text('(____________________)')])), pw.Expanded(child: pw.Column(children: [pw.Text('Penyewa'), pw.SizedBox(height: 60), pw.Text('(${widget.user.name})')]))]),
        pw.SizedBox(height: 18),
        pw.Text('Dibuat pada ${DateTime.now().toLocal()}', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
      ]));
      await Printing.layoutPdf(name: 'draft-kontrak-kamar-${widget.room.number}.pdf', onLayout: (_) => pdf.save());
    } catch (e) { if (mounted) showMessage(context, 'PDF kontrak gagal dibuat: $e'); }
    finally { if (mounted) setState(() => _creating = false); }
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.room.typeIndex >= 0 && widget.room.typeIndex < roomTypes.length ? roomTypes[widget.room.typeIndex] : null;
    return WorkspacePage(appBar: AppBar(title: const Text('Kontrak Sewa Digital')), body: ListView(padding: const EdgeInsets.all(16), children: [
      Card(child: ListTile(leading: const Icon(Icons.description_outlined, size: 32), title: const Text('Draft Perjanjian Sewa'), subtitle: const Text('PDF yang dapat dicetak dan dilengkapi bersama pengelola.'))),
      const SizedBox(height: 10),
      InfoRow(label: 'Nama penyewa', value: widget.user.name),
      InfoRow(label: 'Kamar', value: widget.room.number),
      InfoRow(label: 'Tipe', value: type?.name ?? '-'),
      InfoRow(label: 'Mulai sewa', value: widget.room.checkIn == null ? '-' : formatDate(widget.room.checkIn!)),
      InfoRow(label: 'Akhir sewa', value: widget.room.checkOut == null ? '-' : formatDate(widget.room.checkOut!)),
      const SizedBox(height: 14),
      const Card(color: Color(0xfffff6e5), child: Padding(padding: EdgeInsets.all(14), child: Text('Catatan: kontrak ini masih berupa draft. Admin dan penghuni wajib meninjau nominal, tanggal, deposit, aturan, serta mengisi persetujuan dan tanda tangan sebelum dokumen dipakai sebagai perjanjian final.'))),
      const SizedBox(height: 12),
      SizedBox(height: 52, child: FilledButton.icon(onPressed: _creating ? null : _export, icon: _creating ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.picture_as_pdf_outlined), label: Text(_creating ? 'Membuat PDF...' : 'Buat / Cetak Kontrak PDF'))),
    ]));
  }
}
