import '../../widgets/workspace_page.dart';
import '../../services/report_export_service.dart';
import 'payment_analytics_page.dart';
// ============================================================
// LAPORAN KEUANGAN
// ============================================================

import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import '../../models/models.dart';
import '../../widgets/widgets.dart';

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  late DateTime selectedMonth; // bulan laporan yang dipilih
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    selectedMonth = DateTime(today.year, today.month);
    appDataRevision.addListener(_refreshData);
  }

  void _refreshData() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    appDataRevision.removeListener(_refreshData);
    super.dispose();
  }

  // Transaksi pada bulan yang dipilih
  List<TransactionData> get monthTransactions =>
      transactions.where((t) => transactionInMonth(t, selectedMonth)).toList();

  double get totalIncome => monthTransactions
      .where((t) => t.type == 'Pemasukan' && !t.isDepositReceived)
      .fold<double>(0.0, (sum, t) => sum + t.amount);

  double get totalExpense => monthTransactions
      .where((t) => t.type == 'Pengeluaran' && !t.isDepositRefund)
      .fold<double>(0.0, (sum, t) => sum + t.amount);

  double get totalDepositReceived => monthTransactions
      .where((t) => t.isDepositReceived)
      .fold<double>(0.0, (sum, t) => sum + t.amount);

  double get totalDepositRefunded => monthTransactions
      .where((t) => t.isDepositRefund)
      .fold<double>(0.0, (sum, t) => sum + t.amount);

  double get depositNetMovement => totalDepositReceived - totalDepositRefunded;

  Future<void> _exportPdf() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      await ReportExportService.exportPdf(
        month: selectedMonth, transactions: monthTransactions,
        income: totalIncome, expense: totalExpense,
        depositReceived: totalDepositReceived, depositRefunded: totalDepositRefunded,
      );
    } catch (e) {
      if (mounted) showMessage(context, 'PDF gagal dibuat: $e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportExcel() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      await ReportExportService.exportExcel(
        month: selectedMonth, transactions: monthTransactions,
        income: totalIncome, expense: totalExpense,
        depositReceived: totalDepositReceived, depositRefunded: totalDepositRefunded,
      );
      if (mounted) showMessage(context, 'File Excel berhasil diunduh.');
    } catch (e) {
      if (mounted) showMessage(context, 'Excel gagal dibuat: $e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppDataScope.watch(context);
    final balance = totalIncome - totalExpense;
    final maxAmount = totalIncome > totalExpense ? totalIncome : totalExpense;
    // 6 bulan terakhir (termasuk bulan ini)
    final months = List.generate(
      6,
      (index) => DateTime(today.year, today.month - index),
    );

    return WorkspacePage(
      appBar: AppBar(title: const Text('Laporan Keuangan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.query_stats),
              title: const Text('Analisis Pembayaran Penghuni'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PaymentAnalyticsPage()),
              ),
            ),
          ),
          StayBanner(label: monthLabel(selectedMonth), title: formatRupiah(balance), detail: 'Saldo bersih periode laporan'),
          const SizedBox(height: 6),
          const Text(
            'Laporan dihitung dari transaksi yang tercatat, bukan dari tagihan yang belum dibayar.',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 14),
          // Pilih periode laporan
          DropdownButtonFormField<DateTime>(
            initialValue: selectedMonth,
            decoration: const InputDecoration(
              labelText: 'Periode laporan',
              prefixIcon: Icon(Icons.calendar_month_outlined),
            ),
            items: months
                .map(
                  (m) => DropdownMenuItem(value: m, child: Text(monthLabel(m))),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) setState(() => selectedMonth = value);
            },
          ),
          const SizedBox(height: 16),
          SummaryCard(
            title: 'Pemasukan',
            value: formatRupiah(totalIncome),
            icon: Icons.trending_up,
            color: Colors.green,
          ),
          SummaryCard(
            title: 'Pengeluaran',
            value: formatRupiah(totalExpense),
            icon: Icons.trending_down,
            color: Colors.red,
          ),
          if (depositNetMovement.abs() > 0.009)
            SummaryCard(
              title: 'Pergerakan Deposit Titipan (periode)',
              value: formatRupiah(depositNetMovement),
              icon: Icons.savings_outlined,
              color: Colors.blueGrey,
            ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: OutlinedButton.icon(
              onPressed: _exporting ? null : _exportPdf,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Unduh PDF'),
            )),
            const SizedBox(width: 10),
            Expanded(child: FilledButton.icon(
              onPressed: _exporting ? null : _exportExcel,
              icon: const Icon(Icons.table_view_outlined),
              label: const Text('Unduh Excel'),
            )),
          ]),
          if (_exporting) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),

          const SizedBox(height: 18),
          Text(
            'Pemasukan vs Pengeluaran • ${monthLabel(selectedMonth)}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          FinancialBar(
            title: 'Pemasukan',
            amount: totalIncome,
            maxAmount: maxAmount,
            color: Colors.green,
          ),
          FinancialBar(
            title: 'Pengeluaran',
            amount: totalExpense,
            maxAmount: maxAmount,
            color: Colors.red,
          ),
          const SizedBox(height: 22),
          // Tren 6 bulan
          const Text(
            'Tren 6 Bulan Terakhir',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text(
            'Batang vertikal membandingkan pemasukan dan pengeluaran setiap bulan.',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 12),
          MonthlyTrendChart(
            months: months.reversed.toList(),
            monthLabel: monthLabel,
          ),
          const SizedBox(height: 18),
          // Rincian pengeluaran per kategori pada bulan yang dipilih
          ExpenseBreakdownCard(month: selectedMonth),
          const SizedBox(height: 14),
          // Kondisi keuangan (positif / negatif)
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: balance >= 0 ? lightGreen : Colors.red.shade50,
                child: Icon(
                  balance >= 0
                      ? Icons.check_circle_outline
                      : Icons.warning_amber_outlined,
                  color: balance >= 0 ? Colors.green : Colors.red,
                ),
              ),
              title: const Text(
                'Kondisi Keuangan',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                balance >= 0
                    ? 'Saldo periode ini positif.'
                    : 'Saldo periode ini negatif.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
