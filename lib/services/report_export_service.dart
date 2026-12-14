import 'dart:convert';
import 'download_adapter_stub.dart'
    if (dart.library.js_interop) 'download_adapter_web.dart' as download_adapter;

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/helpers.dart';
import '../models/models.dart';

/// Ekspor laporan untuk arsip admin. File berisi transaksi yang tercatat,
/// bukan tagihan yang masih belum dibayar.
class ReportExportService {
  ReportExportService._();

  static String _fileStem(DateTime month) =>
      'laporan-kosfinance-${month.year}-${month.month.toString().padLeft(2, '0')}';

  static List<TransactionData> _sorted(List<TransactionData> rows) {
    final copy = [...rows];
    copy.sort((a, b) {
      final da = transactionDate(a) ?? DateTime(1970);
      final db = transactionDate(b) ?? DateTime(1970);
      final byDate = da.compareTo(db);
      return byDate != 0 ? byDate : a.id.compareTo(b.id);
    });
    return copy;
  }

  static Future<void> exportPdf({
    required DateTime month,
    required List<TransactionData> transactions,
    required double income,
    required double expense,
    double depositReceived = 0,
    double depositRefunded = 0,
  }) async {
    final rows = _sorted(transactions);
    final pdf = pw.Document();
    final net = income - expense;
    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (context) => [
        pw.Text('KOSFINANCE', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.Text('Laporan Keuangan • ${monthLabel(month)}', style: const pw.TextStyle(fontSize: 13)),
        pw.SizedBox(height: 14),
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey400), borderRadius: pw.BorderRadius.circular(6)),
          child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            _metric('Pemasukan', _rupiah(income)),
            _metric('Pengeluaran', _rupiah(expense)),
            _metric('Saldo bersih', _rupiah(net)),
          ]),
        ),
        if (depositReceived > 0 || depositRefunded > 0) ...[
          pw.SizedBox(height: 8),
          pw.Text('Deposit titipan (bukan pendapatan): diterima ${_rupiah(depositReceived)}, dikembalikan ${_rupiah(depositRefunded)}, pergerakan bersih periode ${_rupiah(depositReceived - depositRefunded)}.', style: const pw.TextStyle(fontSize: 9)),
        ],
        pw.SizedBox(height: 18),
        pw.Text('Rincian Transaksi', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 8),
        pw.TableHelper.fromTextArray(
          headers: const ['Tanggal', 'Keterangan', 'Kategori', 'Jenis', 'Nominal'],
          data: rows.map((t) => [t.date, t.description, t.category, t.type, _rupiah(t.amount)]).toList(),
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8),
          cellStyle: const pw.TextStyle(fontSize: 7.5),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
          border: pw.TableBorder.all(color: PdfColors.grey400, width: .4),
          cellAlignment: pw.Alignment.centerLeft,
          cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
          columnWidths: {
            0: const pw.FlexColumnWidth(1.1),
            1: const pw.FlexColumnWidth(2.8),
            2: const pw.FlexColumnWidth(1.4),
            3: const pw.FlexColumnWidth(1.1),
            4: const pw.FlexColumnWidth(1.6),
          },
        ),
        if (rows.isEmpty) pw.Padding(padding: const pw.EdgeInsets.all(12), child: pw.Text('Tidak ada transaksi pada periode ini.')),
        pw.SizedBox(height: 14),
        pw.Text('Catatan: laporan ini disusun berdasarkan transaksi yang tercatat di sistem pada saat file dibuat.', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
        pw.SizedBox(height: 4),
        pw.Text('Dibuat: ${DateTime.now().toLocal()}', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
      ],
    ));
    await Printing.layoutPdf(name: '${_fileStem(month)}.pdf', onLayout: (_) => pdf.save());
  }

  static pw.Widget _metric(String label, String value) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(label, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
      pw.SizedBox(height: 3),
      pw.Text(value, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
    ],
  );

  static String _rupiah(num value) => formatRupiah(value.toDouble());

  static Future<void> exportExcel({
    required DateTime month,
    required List<TransactionData> transactions,
    required double income,
    required double expense,
    double depositReceived = 0,
    double depositRefunded = 0,
  }) async {
    if (!kIsWeb) throw UnsupportedError('Unduh Excel saat ini disediakan untuk Flutter Web.');
    final rows = _sorted(transactions);
    final net = income - expense;
    final sheetRows = <List<Object?>>[
      ['KOSFINANCE - LAPORAN KEUANGAN'],
      ['Periode', monthLabel(month)],
      [],
      ['Ringkasan', 'Nominal (Rp)'],
      ['Pemasukan', income],
      ['Pengeluaran', expense],
      ['Saldo Bersih', net],
      ['Deposit Titipan Diterima (bukan pendapatan)', depositReceived],
      ['Deposit Titipan Dikembalikan', depositRefunded],
      ['Pergerakan Bersih Deposit Periode', depositReceived - depositRefunded],
      [],
      ['Tanggal', 'Keterangan', 'Kategori', 'Jenis', 'Nominal (Rp)'],
      ...rows.map((t) => [t.date, t.description, t.category, t.type, t.amount]),
    ];
    final xml = _sheetXml(sheetRows);
    final archive = Archive();
    void add(String path, String content) {
      final bytes = utf8.encode(content);
      archive.addFile(ArchiveFile(path, bytes.length, bytes));
    }
    add('[Content_Types].xml', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>''');
    add('_rels/.rels', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>''');
    add('xl/workbook.xml', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="Laporan" sheetId="1" r:id="rId1"/></sheets></workbook>''');
    add('xl/_rels/workbook.xml.rels', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/></Relationships>''');
    add('xl/worksheets/sheet1.xml', xml);
    final encoded = ZipEncoder().encode(archive);
    final bytes = Uint8List.fromList(encoded);
    download_adapter.downloadBytes(
      bytes,
      filename: '${_fileStem(month)}.xlsx',
      mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
  }

  static String _sheetXml(List<List<Object?>> rows) {
    const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    String columnName(int index) {
      var n = index + 1;
      var out = '';
      while (n > 0) {
        final remainder = (n - 1) % 26;
        out = letters[remainder] + out;
        n = (n - 1) ~/ 26;
      }
      return out;
    }
    final buffer = StringBuffer('<?xml version="1.0" encoding="UTF-8" standalone="yes"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>');
    for (var r = 0; r < rows.length; r++) {
      buffer.write('<row r="${r + 1}">');
      for (var c = 0; c < rows[r].length; c++) {
        final value = rows[r][c];
        if (value == null || value.toString().isEmpty) continue;
        final ref = '${columnName(c)}${r + 1}';
        if (value is num) {
          buffer.write('<c r="$ref"><v>$value</v></c>');
        } else {
          buffer.write('<c r="$ref" t="inlineStr"><is><t xml:space="preserve">${_xmlEscape(value.toString())}</t></is></c>');
        }
      }
      buffer.write('</row>');
    }
    buffer.write('</sheetData></worksheet>');
    return buffer.toString();
  }

  static String _xmlEscape(String value) => value
      .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}
