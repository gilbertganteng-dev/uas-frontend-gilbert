import 'dart:async';
import 'dart:math' as math;

import '../../widgets/workspace_page.dart';

import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import '../../services/api_service.dart';

class PaymentAnalyticsPage extends StatelessWidget {
  const PaymentAnalyticsPage({super.key});

  @override
  Widget build(BuildContext context) => WorkspacePage(
    appBar: AppBar(title: const Text('Analisis Pembayaran')),
    body: const SingleChildScrollView(
      padding: EdgeInsets.all(16),
      child: PaymentAnalyticsPanel(),
    ),
  );
}

/// The server owns the classification, date boundaries and unique-person counts.
class PaymentAnalyticsPanel extends StatefulWidget {
  final bool compact;
  const PaymentAnalyticsPanel({super.key, this.compact = false});

  @override
  State<PaymentAnalyticsPanel> createState() => _PaymentAnalyticsPanelState();
}

class _PaymentAnalyticsPanelState extends State<PaymentAnalyticsPanel> {
  late DateTime _month;
  int _months = 6;
  int _nearDays = 3;
  int _request = 0;
  String _search = '';
  String _sort = 'late_count';
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _data;
  Timer? _dateRefreshTimer;
  late String _lastJakartaDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));
    _month = DateTime(now.year, now.month);
    _lastJakartaDate = _jakartaDateKey(now);
    appDataRevision.addListener(_reload);
    _dateRefreshTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      final current = DateTime.now().toUtc().add(const Duration(hours: 7));
      final dateKey = _jakartaDateKey(current);
      if (dateKey != _lastJakartaDate) {
        _lastJakartaDate = dateKey;
        _reload();
      }
    });
    _reload();
  }

  String _jakartaDateKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _dateRefreshTimer?.cancel();
    appDataRevision.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    final month = '${_month.year}-${_month.month.toString().padLeft(2, '0')}';
    try {
      final response = await ApiService.get(
        'reports/payment-behavior?month=$month&months=$_months&near_due_days=$_nearDays',
      );
      if (!mounted || request != _request) return;
      setState(() {
        _data = Map<String, dynamic>.from(response['data'] as Map);
        _loading = false;
      });
    } catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _pickMonth() async {
    final value = await showDatePicker(
      context: context,
      initialDate: _month,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
      helpText: 'Pilih tanggal pada bulan akhir laporan',
    );
    if (value == null || !mounted) return;
    setState(() => _month = DateTime(value.year, value.month));
    await _reload();
  }

  void _openFull() => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const PaymentAnalyticsPage()));

  Widget _metric(
    String title,
    String value,
    Color color,
    String caption,
    IconData icon,
  ) {
    final parts = value.split(' ');
    final count = parts.isEmpty ? value : parts.first;
    final suffix = parts.length > 1 ? parts.skip(1).join(' ') : '';

    return SizedBox(
      width: widget.compact ? 176 : 204,
      height: widget.compact ? 116 : 126,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: EdgeInsets.all(widget.compact ? 10 : 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: widget.compact ? 29 : 32,
                    height: widget.compact ? 29 : 32,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 18, color: color),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Semantics(
                      container: true,
                      label: value,
                      child: ExcludeSemantics(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                count,
                                style: TextStyle(
                                  fontSize: widget.compact ? 20 : 23,
                                  height: 1,
                                  fontWeight: FontWeight.w800,
                                  color: color,
                                ),
                              ),
                              if (suffix.isNotEmpty) ...[
                                const SizedBox(width: 4),
                                Text(
                                  suffix,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: color,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: widget.compact ? 11 : 12,
                  height: 1.15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                caption,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: widget.compact ? 9 : 10,
                      height: 1.15,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppDataScope.watch(context);
    final data = _data;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Ketepatan Pembayaran',
                style: TextStyle(fontSize: widget.compact ? 19 : 21, fontWeight: FontWeight.bold),
              ),
            ),
            if (widget.compact)
              TextButton(
                onPressed: _openFull,
                child: const Text('Lihat analisis'),
              ),
            IconButton(
              tooltip: 'Muat ulang analisis',
              onPressed: _loading ? null : _reload,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        if (!widget.compact) ...[
          const Text(
            'Tagihan bulanan dan perpanjangan. Booking tidak dimasukkan. Riwayat penghuni tetap dihitung meskipun kamar sudah kosong; tunggakan dan pengajuan pending dipisahkan.',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _pickMonth,
                icon: const Icon(Icons.calendar_month),
                label: Text(monthLabel(_month)),
              ),
              SizedBox(
                width: 160,
                child: DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: _months,
                  decoration: const InputDecoration(
                    labelText: 'Rentang laporan',
                  ),
                  items: [3, 6, 12, 24]
                      .map(
                        (n) =>
                            DropdownMenuItem(value: n, child: Text('$n bulan')),
                      )
                      .toList(),
                  onChanged: (n) {
                    if (n != null) {
                      setState(() => _months = n);
                      _reload();
                    }
                  },
                ),
              ),
              SizedBox(
                width: 190,
                child: DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: _nearDays,
                  decoration: const InputDecoration(
                    labelText: 'Mendekati jatuh tempo',
                  ),
                  items: [0, 1, 3, 7]
                      .map(
                        (n) => DropdownMenuItem(
                          value: n,
                          child: Text(
                            n == 0 ? 'Hari jatuh tempo' : 'H-$n sampai H-0',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (n) {
                    if (n != null) {
                      setState(() => _nearDays = n);
                      _reload();
                    }
                  },
                ),
              ),
            ],
          ),
        ],
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                  TextButton(
                    onPressed: _reload,
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          )
        else if (data != null)
          ..._content(data),
      ],
    );
  }

  List<Widget> _content(Map<String, dynamic> data) {
    final summary = Map<String, dynamic>.from(data['summary'] as Map);
    final residents = _rows(data['residents']);
    final visible =
        residents
            .where(
              (r) => '${r['name']} ${r['user_id']} ${r['phone']} ${r['email']} ${r['room']}'.toLowerCase().contains(
                _search.toLowerCase(),
              ),
            )
            .toList()
          ..sort((a, b) => _number(b[_sort]).compareTo(_number(a[_sort])));
    final attentionResidents = residents.where((resident) =>
      _number(resident['late_count']) > 0 ||
      _number(resident['overdue_count']) > 0 ||
      _number(resident['pending_count']) > 0,
    ).toList()
      ..sort((a, b) {
        final overdue = _number(b['overdue_count']).compareTo(_number(a['overdue_count']));
        if (overdue != 0) return overdue;
        final pending = _number(b['pending_count']).compareTo(_number(a['pending_count']));
        if (pending != 0) return pending;
        return _number(b['late_count']).compareTo(_number(a['late_count']));
      });
    final nearDays = data['near_due_days'];
    return [
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _metric(
            'Sedang menunggak',
            '${summary['overdue_residents']} penghuni',
            Colors.red,
            '${summary['overdue_bills']} tagihan • per ${data['as_of']}',
            Icons.warning_amber_rounded,
          ),
          _metric(
            'Pernah membayar terlambat',
            '${summary['late_residents']} penghuni',
            Colors.deepOrange,
            'Pembayaran terverifikasi dalam rentang laporan',
            Icons.trending_down_rounded,
          ),
          _metric(
            'Bayar mendekati jatuh tempo',
            '${summary['near_due_residents']} penghuni',
            Colors.orange.shade800,
            'H-$nearDays sampai H-0 • terverifikasi',
            Icons.schedule_rounded,
          ),
          _metric(
              'Menunggu verifikasi, lewat tempo',
              '${summary['pending_overdue_residents']} penghuni',
              Colors.indigo,
              '${summary['pending_overdue_bills']} tagihan • bukan tunggakan belum diajukan',
              Icons.hourglass_top_rounded,
            ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        'Periode jatuh tempo: ${data['from']} — ${data['to']}. Satu penghuni dihitung sekali per kategori dan dapat masuk lebih dari satu kategori.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      if (!widget.compact) ...[
        const SizedBox(height: 8),
        Text(
          'Klasifikasi memakai tanggal pengajuan pembayaran yang akhirnya disetujui admin, menurut ${data['timezone']}. Ini bukan verifikasi otomatis tanggal transfer bank.',
        ),
        if (_number(summary['unknown_payment_dates']) > 0)
          Card(
            color: Colors.amber.shade50,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                '${summary['unknown_payment_dates']} pembayaran lama tidak memiliki waktu pengajuan. Data ini tidak diberi label terlambat atau mendekati jatuh tempo.',
              ),
            ),
          ),
        const SizedBox(height: 18),
        const Text(
          'Penghuni yang perlu diperhatikan',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const Text('Nama penghuni ditampilkan langsung agar admin dapat menghubungi orang yang tepat.'),
        const SizedBox(height: 8),
        if (attentionResidents.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.check_circle_outline, color: Colors.green),
              title: Text('Tidak ada penghuni yang terlambat atau menunggak.'),
            ),
          )
        else
          ...attentionResidents.map((resident) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: _number(resident['overdue_count']) > 0
                    ? Colors.red.shade50
                    : Colors.orange.shade50,
                child: Icon(
                  _number(resident['overdue_count']) > 0 ? Icons.warning_amber_rounded : Icons.schedule,
                  color: _number(resident['overdue_count']) > 0 ? Colors.red : Colors.deepOrange,
                ),
              ),
              title: Text('${resident['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                'Kamar ${resident['room'] ?? '-'}${resident['room_type'] == null ? '' : ' • ${resident['room_type']}'}\n'
                '${resident['phone'] ?? 'Nomor HP belum tersedia'} • ID penghuni ${resident['user_id']}\n'
                '${resident['email'] ?? 'Email belum tersedia'}\n'
                '${_number(resident['late_count'])} kali terlambat • ${_number(resident['overdue_count'])} belum dibayar • ${_number(resident['pending_count'])} menunggu verifikasi',
              ),
              isThreeLine: true,
              trailing: resident['max_late_days'] != null && _number(resident['max_late_days']) > 0
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('${resident['max_late_days']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.red)),
                        const Text('hari', style: TextStyle(fontSize: 11, color: Colors.grey)),
                      ],
                    )
                  : null,
            ),
          )),
        const SizedBox(height: 18),
        const Text(
          'Tren pembayaran terverifikasi',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const Text(
          'Jumlah tagihan menurut bulan jatuh tempo; bukan jumlah penghuni. Ketuk batang untuk melihat angkanya.',
        ),
        PaymentTrendChart(rows: _rows(data['trend'])),
        const SizedBox(height: 20),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(
            'Tunggakan saat ini • ${formatRupiah(double.tryParse('${summary['overdue_amount']}') ?? 0)}',
          ),
          subtitle: const Text(
            'Seluruh periode, termasuk sebelum rentang laporan. Pengajuan pending ditampilkan terpisah.',
          ),
          children: _rows(data['outstanding']).isEmpty
              ? [
                  const ListTile(
                    title: Text('Tidak ada tagihan lewat jatuh tempo.'),
                  ),
                ]
              : _rows(data['outstanding'])
                    .map(
                      (row) => ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        leading: const Icon(Icons.person_outline, color: Colors.deepOrange),
                        title: Text('${row['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          'Kamar ${row['room'] ?? '-'}${row['room_type'] == null ? '' : ' • ${row['room_type']}'}\n'
                          '${row['phone'] ?? 'Nomor HP belum tersedia'} • ID penghuni ${row['user_id']} • Tagihan #${row['bill_id']}\n'
                          '${row['email'] ?? 'Email belum tersedia'}\n'
                          '${_submissionTiming(row)}\n'
                          'Jatuh tempo ${row['due_date']} • ${row['days_overdue']} hari lewat tempo • ${row['status'] == 'pending' ? 'Pembayaran menunggu verifikasi' : 'Belum dibayar'}',
                        ),
                        isThreeLine: true,
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(formatRupiah(double.tryParse('${row['amount']}') ?? 0), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            const SizedBox(height: 4),
                            Text('${row['days_overdue']} hari', style: const TextStyle(color: Colors.red, fontSize: 11)),
                          ],
                        ),
                      ),
                    )
                    .toList(),
        ),
        const SizedBox(height: 20),
        const Text(
          'Pola pembayaran per penghuni',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const Text(
          'Bandingkan frekuensi dengan jumlah pembayaran yang diketahui. Satu keterlambatan saja belum cukup untuk menyimpulkan kebiasaan.',
        ),
        const SizedBox(height: 12),
        TextField(
          decoration: const InputDecoration(
            labelText: 'Cari nama, kamar, atau nomor HP',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (value) => setState(() => _search = value),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: _sort,
          decoration: const InputDecoration(labelText: 'Urutkan penghuni'),
          items: const [
            DropdownMenuItem(
              value: 'late_count',
              child: Text('Paling sering terlambat'),
            ),
            DropdownMenuItem(
              value: 'near_due_count',
              child: Text('Paling sering mendekati jatuh tempo'),
            ),
            DropdownMenuItem(
              value: 'max_late_days',
              child: Text('Keterlambatan terlama'),
            ),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _sort = value);
          },
        ),
        if (visible.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('Tidak ada data penghuni yang cocok.'),
          ),
        ...visible.map(
          (resident) => Card(
            child: ExpansionTile(
              key: ValueKey('resident-${resident['user_id']}'),
              title: Text('${resident['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                'Kamar ${resident['room'] ?? '-'}${resident['room_type'] == null ? '' : ' • ${resident['room_type']}'} • ID ${resident['user_id']}\n'
                '${resident['phone'] ?? 'Nomor HP belum tersedia'}\n'
                '${resident['late_count']} terlambat • ${resident['near_due_count']} mendekati jatuh tempo • ${resident['overdue_count']} menunggak',
              ),
              childrenPadding: const EdgeInsets.all(12),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Proporsi terlambat: ${resident['late_rate'] == null ? '—' : '${resident['late_rate']}%'} • Rata-rata keterlambatan: ${resident['average_late_days']} hari • Terlama: ${resident['max_late_days']} hari',
                ),
                PaymentTrendChart(rows: _rows(resident['trend'])),
                ..._rows(resident['payments']).map(
                  (payment) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${resident['name']} • Tagihan #${payment['bill_id']}',
                    ),
                    subtitle: Text(
                      'Kamar ${payment['room'] ?? '-'}${payment['room_type'] == null ? '' : ' • ${payment['room_type']}'}\nJatuh tempo: ${payment['due_date']} • ${_paymentLabel(payment)}',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ];
  }
}

List<Map<String, dynamic>> _rows(dynamic value) => (value as List? ?? [])
    .map((row) => Map<String, dynamic>.from(row as Map))
    .toList();
int _number(dynamic value) => (value as num?)?.toInt() ?? 0;
String _submissionTiming(Map<String, dynamic> bill) {
  final days = bill['days_from_due_at_submission'] as num?;
  if (days == null) {
    return bill['status'] == 'pending'
        ? 'Waktu pengajuan belum tercatat'
        : 'Belum ada pengajuan pembayaran';
  }
  if (days > 0) return 'Pengajuan terlambat ${days.toInt()} hari';
  if (days == 0) return 'Pengajuan pada hari jatuh tempo';
  return 'Pengajuan ${days.abs().toInt()} hari sebelum jatuh tempo';
}

String _paymentLabel(Map<String, dynamic> payment) {
  final days = payment['days_from_due'] as num?;
  if (days == null) return 'Waktu pengajuan tidak diketahui';
  if (days > 0) return 'Terlambat ${days.toInt()} hari';
  if (days == 0) return 'Diajukan pada hari jatuh tempo';
  return 'Diajukan ${days.abs().toInt()} hari sebelum jatuh tempo';
}

/// Horizontal scrolling keeps monthly labels readable on small screens.
/// Text values and tooltips provide an accessible alternative to color.
class PaymentTrendChart extends StatelessWidget {
  final List<Map<String, dynamic>> rows;
  const PaymentTrendChart({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    final maximum = rows.fold<int>(
      1,
      (max, row) => math.max(
        max,
        math.max(_number(row['late_count']), _number(row['near_due_count'])),
      ),
    );
    Widget bar(int count, Color color, String label) => Tooltip(
      triggerMode: TooltipTriggerMode.tap,
      message: '$label: $count tagihan',
      child: Semantics(
        label: '$label: $count tagihan',
        child: SizedBox(
          width: 30,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text('$count', style: const TextStyle(fontSize: 12)),
              AnimatedContainer(
                duration: const Duration(milliseconds: 650),
                curve: Curves.easeOutCubic,
                height: count == 0 ? 2 : 110 * count / maximum,
                width: 22,
                decoration: BoxDecoration(
                  color: count == 0 ? Colors.grey.shade200 : color,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        const Wrap(
          spacing: 16,
          children: [
            Text('■ Terlambat', style: TextStyle(color: Colors.deepOrange)),
            Text(
              '■ Mendekati jatuh tempo',
              style: TextStyle(color: Colors.indigo),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: rows
                .map(
                  (row) => SizedBox(
                    width: 86,
                    child: Column(
                      children: [
                        SizedBox(
                          height: 140,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              bar(
                                _number(row['late_count']),
                                Colors.deepOrange,
                                '${row['month']} terlambat',
                              ),
                              bar(
                                _number(row['near_due_count']),
                                Colors.indigo,
                                '${row['month']} mendekati jatuh tempo',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${row['month']}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}
