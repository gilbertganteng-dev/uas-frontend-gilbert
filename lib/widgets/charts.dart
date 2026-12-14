// ============================================================
// GRAFIK & KARTU RINGKASAN KEUANGAN
// ============================================================

import 'package:flutter/material.dart';

import '../core/helpers.dart';
import '../data/data.dart';

// ------------------------------------------------------------
// GRAFIK TREN BULANAN
// Grafik batang vertikal untuk membandingkan pemasukan dan pengeluaran per bulan.
// ------------------------------------------------------------

class MonthlyTrendChart extends StatelessWidget {
  final List<DateTime> months;
  final String Function(DateTime) monthLabel;

  const MonthlyTrendChart({
    super.key,
    required this.months,
    required this.monthLabel,
  });

  String _shortAmount(double value) {
    if (value <= 0) return '0';
    if (value >= 1000000000) return '${(value / 1000000000).toStringAsFixed(1)} M';
    if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)} jt';
    if (value >= 1000) return '${(value / 1000).round()} rb';
    return value.round().toString();
  }

  @override
  Widget build(BuildContext context) {
    final data = months.map((month) {
      final items = transactions.where((t) => transactionInMonth(t, month));
      return <String, Object>{
        'month': month,
        'income': items
            .where((t) => t.type == 'Pemasukan' && !t.isDepositReceived)
            .fold<double>(0, (sum, t) => sum + t.amount),
        'expense': items
            .where((t) => t.type == 'Pengeluaran' && !t.isDepositRefund)
            .fold<double>(0, (sum, t) => sum + t.amount),
      };
    }).toList();

    final maxAmount = data.fold<double>(0, (maxValue, row) {
      final income = row['income'] as double;
      final expense = row['expense'] as double;
      final current = income > expense ? income : expense;
      return current > maxValue ? current : maxValue;
    });
    final colors = Theme.of(context).colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tren Keuangan Bulanan',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Perbandingan pemasukan dan pengeluaran setiap bulan',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            const Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                _ChartLegend(color: Color(0xFF21966B), label: 'Pemasukan'),
                _ChartLegend(color: Color(0xFFE16B65), label: 'Pengeluaran'),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 194,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _ChartGridPainter(
                        color: colors.outlineVariant.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: data.map((row) {
                      final month = row['month'] as DateTime;
                      final income = row['income'] as double;
                      final expense = row['expense'] as double;
                      final maxBarHeight = 128.0;
                      final incomeHeight = maxAmount == 0
                          ? 2.0
                          : (income / maxAmount * maxBarHeight)
                              .clamp(2.0, maxBarHeight)
                              .toDouble();
                      final expenseHeight = maxAmount == 0
                          ? 2.0
                          : (expense / maxAmount * maxBarHeight)
                              .clamp(2.0, maxBarHeight)
                              .toDouble();
                      final label = monthLabel(month).split(' ').first;
                      final shortLabel = label.length > 3
                          ? label.substring(0, 3)
                          : label;

                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Column(
                            children: [
                              SizedBox(
                                height: 22,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    _shortAmount(income),
                                    style: const TextStyle(
                                      color: Color(0xFF187A57),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Tooltip(
                                        message:
                                            'Pemasukan $shortLabel: ${formatRupiah(income)}',
                                        child: _AnimatedChartBar(
                                          height: incomeHeight,
                                          color: const Color(0xFF21966B),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Tooltip(
                                        message:
                                            'Pengeluaran $shortLabel: ${formatRupiah(expense)}',
                                        child: _AnimatedChartBar(
                                          height: expenseHeight,
                                          color: const Color(0xFFE16B65),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                height: 20,
                                child: Text(
                                  shortLabel,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Arahkan atau ketuk batang untuk melihat nominal lengkap.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChartLegend extends StatelessWidget {
  final Color color;
  final String label;

  const _ChartLegend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      );
}

class _AnimatedChartBar extends StatelessWidget {
  final double height;
  final Color color;

  const _AnimatedChartBar({required this.height, required this.color});

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 720),
        curve: Curves.easeOutCubic,
        width: 13,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
        ),
      );
}

class _ChartGridPainter extends CustomPainter {
  final Color color;

  const _ChartGridPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var index = 0; index < 4; index++) {
      final y = size.height * (0.20 + index * 0.22);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ChartGridPainter oldDelegate) =>
      oldDelegate.color != color;
}

// ------------------------------------------------------------
// KARTU PENGELUARAN PER KATEGORI
// Menjawab pertanyaan admin: "pengeluaran bulan ini berapa, dan untuk apa saja?"
// Dipakai di Dashboard Admin dan Laporan Keuangan.
// ------------------------------------------------------------

class ExpenseBreakdownCard extends StatelessWidget {
  final DateTime month; // bulan yang dirinci

  const ExpenseBreakdownCard({super.key, required this.month});

  @override
  Widget build(BuildContext context) {
    final items = expenseBreakdown(month); // sudah terurut dari terbesar
    final total = items.fold<double>(0.0, (sum, e) => sum + e.value);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pengeluaran per Kategori • ${monthLabel(month)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('Total ${formatRupiah(total)}', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            if (items.isEmpty)
              const Text('Belum ada pengeluaran pada bulan ini.', style: TextStyle(color: Colors.grey))
            else
              ...items.map((e) {
                final percent = total == 0 ? 0.0 : e.value / total; // porsi terhadap total
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(expenseIcon(e.key), size: 20, color: Colors.red),
                          const SizedBox(width: 8),
                          Expanded(child: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w600))),
                          Text('${formatRupiah(e.value)} (${(percent * 100).round()}%)', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: percent.clamp(0.0, 1.0).toDouble()),
                          duration: const Duration(milliseconds: 650),
                          curve: Curves.easeOutCubic,
                          builder: (context, animatedValue, _) => LinearProgressIndicator(
                            value: animatedValue,
                            minHeight: 8,
                            color: Colors.red,
                            backgroundColor: Colors.red.withValues(alpha: 0.10),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
