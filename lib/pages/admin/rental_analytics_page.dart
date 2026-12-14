import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../services/api_service.dart';
import '../../widgets/workspace_page.dart';

class RentalAnalyticsPage extends StatelessWidget {
  const RentalAnalyticsPage({super.key});

  @override
  Widget build(BuildContext context) => WorkspacePage(
        appBar: AppBar(title: const Text('Analitik Penyewaan')),
        body: const SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: RentalAnalyticsPanel(),
        ),
      );
}

class RentalAnalyticsPanel extends StatefulWidget {
  final bool compact;

  const RentalAnalyticsPanel({super.key, this.compact = false});

  @override
  State<RentalAnalyticsPanel> createState() => _RentalAnalyticsPanelState();
}

class _RentalAnalyticsPanelState extends State<RentalAnalyticsPanel> {
  late DateTime _month;
  int _months = 6;
  int _request = 0;
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _data;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));
    _month = DateTime(now.year, now.month);
    _reload();
  }

  static int _int(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static double _double(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  static Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  static List<Map<String, dynamic>> _list(dynamic value) => value is List
      ? value.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList()
      : <Map<String, dynamic>>[];

  Future<void> _reload() async {
    final request = ++_request;
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    final month = '${_month.year}-${_month.month.toString().padLeft(2, '0')}';
    try {
      final response = await ApiService.get(
        'reports/rental-analytics?month=$month&months=$_months',
      );
      if (!mounted || request != _request) return;
      setState(() {
        _data = _map(response['data']);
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
      helpText: 'Pilih bulan akhir analisis',
    );
    if (value == null || !mounted) return;
    setState(() => _month = DateTime(value.year, value.month));
    await _reload();
  }

  void _openFull() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const RentalAnalyticsPage(),
      ),
    );
  }

  Widget _metric({
    required String title,
    required String value,
    required String detail,
    required IconData icon,
    required Color color,
  }) {
    return SizedBox(
      width: widget.compact ? 176 : 220,
      height: widget.compact ? 116 : null,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: EdgeInsets.all(widget.compact ? 10 : 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: widget.compact ? 29 : 38,
                    height: widget.compact ? 29 : 38,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: color, size: widget.compact ? 18 : 21),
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
                          child: Text(
                            value,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: widget.compact ? 19 : 21,
                              height: 1,
                              fontWeight: FontWeight.w800,
                              color: color,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: widget.compact ? 7 : 10),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: widget.compact ? 11 : 13,
                  height: 1.15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                detail,
                maxLines: widget.compact ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: widget.compact ? 9 : null,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, {String? subtitle}) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            if (subtitle != null) ...[
              const SizedBox(height: 3),
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
        ),
      );

  Widget _statusTile(String label, int count, Color color, IconData icon) {
    return SizedBox(
      width: widget.compact ? 130 : 150,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Icon(icon, color: color, size: 21),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$count', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                    Text(label, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _revenueChart(List<Map<String, dynamic>> rows) {
    if (rows.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Belum ada transaksi pembayaran tagihan sewa pada periode ini.'),
        ),
      );
    }

    final maxRevenue = rows.fold<double>(
      0,
      (maximum, row) => maximum > _double(row['net_revenue'])
          ? maximum
          : _double(row['net_revenue']),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          children: rows.take(widget.compact ? 4 : 10).map((row) {
            final revenue = _double(row['net_revenue']);
            final fraction = maxRevenue <= 0 ? 0.0 : (revenue / maxRevenue).clamp(0.0, 1.0).toDouble();
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          row['room_type']?.toString() ?? 'Tipe kamar',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        formatRupiah(revenue),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: fraction),
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.easeOutCubic,
                      builder: (context, animatedValue, _) => LinearProgressIndicator(
                        value: animatedValue,
                        minHeight: 9,
                        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                        color: primaryGreen,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${_int(row['confirmed_payment_entries'])} entri pembayaran bersih',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _popularityList(List<Map<String, dynamic>> rows) {
    if (rows.isEmpty) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.info_outline),
          title: Text('Belum ada permintaan booking pada periode ini.'),
        ),
      );
    }

    return Card(
      child: Column(
        children: rows.take(widget.compact ? 3 : 10).toList().asMap().entries.map((entry) {
          final row = entry.value;
          final requests = _int(row['booking_requests']);
          final successful = _int(row['successful_bookings']);
          return Column(
            children: [
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: primaryGreen.withValues(alpha: 0.10),
                  child: Text('${entry.key + 1}', style: const TextStyle(color: primaryGreen, fontWeight: FontWeight.bold)),
                ),
                title: Text(row['room_type']?.toString() ?? 'Tipe kamar', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                '$requests permintaan • $successful lunas'
                ' • konversi ${_double(row['conversion_rate']).toStringAsFixed(0)}%',
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${_double(row['request_share_rate']).toStringAsFixed(1)}%',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                  const Text('porsi', style: TextStyle(fontSize: 10, color: Colors.grey)),
                ],
              ),
              ),
              if (entry.key != rows.take(widget.compact ? 3 : 10).length - 1)
                const Divider(height: 1, indent: 16, endIndent: 16),
            ],
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final summary = _map(data?['summary']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Analitik Penyewaan',
                style: TextStyle(fontSize: widget.compact ? 19 : 20, fontWeight: FontWeight.w800),
              ),
            ),
            if (widget.compact)
              TextButton(onPressed: _openFull, child: const Text('Lihat detail')),
            IconButton(
              tooltip: 'Muat ulang',
              onPressed: _loading ? null : _reload,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        if (!widget.compact) ...[
          Text(
            'Performa kamar, pendapatan sewa, durasi kontrak awal, dan permintaan booking.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _pickMonth,
                icon: const Icon(Icons.calendar_month_outlined),
                label: Text(monthLabel(_month)),
              ),
              SizedBox(
                width: 170,
                child: DropdownButtonFormField<int>(
                  initialValue: _months,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Rentang analisis'),
                  items: [3, 6, 12, 24]
                      .map((value) => DropdownMenuItem(value: value, child: Text('$value bulan')))
                      .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _months = value);
                    _reload();
                  },
                ),
              ),
            ],
          ),
        ],
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                  TextButton(onPressed: _reload, child: const Text('Coba lagi')),
                ],
              ),
            ),
          )
        else if (data != null) ...[
          if (!widget.compact)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('Periode: ${data['from']} s.d. ${data['to']} • Snapshot kamar per ${data['as_of']}'),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _metric(
                title: 'Tingkat keterisian',
                value: '${_double(summary['occupancy_rate']).toStringAsFixed(1)}%',
                detail: '${_int(summary['occupied_rooms'])}/${_int(summary['total_rooms'])} kamar',
                icon: Icons.meeting_room_outlined,
                color: Colors.blue,
              ),
              _metric(
                title: 'Pendapatan sewa bersih',
                value: formatRupiah(_double(summary['rental_revenue'])),
                detail: 'Periode terpilih',
                icon: Icons.payments_outlined,
                color: Colors.green,
              ),
              _metric(
                title: 'Rata-rata kontrak awal',
                value: summary['average_initial_duration_months'] == null
                    ? 'Belum ada data'
                    : '${_double(summary['average_initial_duration_months']).toStringAsFixed(1)} bln',
                detail: '${_int(summary['initial_contract_count'])} kontrak lunas',
                icon: Icons.timelapse_outlined,
                color: Colors.deepPurple,
              ),
              _metric(
                title: 'Permintaan booking',
                value: '${_int(summary['booking_requests'])}',
                detail: '${_int(summary['successful_bookings'])} berhasil dibayar',
                icon: Icons.bookmark_added_outlined,
                color: Colors.orange.shade800,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (!widget.compact) ...[
            _sectionTitle('Kondisi kamar saat ini'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _statusTile('Tersedia', _int(summary['available_rooms']), Colors.green, Icons.check_circle_outline),
                _statusTile('Dipesan', _int(summary['booked_rooms']), Colors.orange, Icons.event_available_outlined),
                _statusTile('Terisi', _int(summary['occupied_rooms']), Colors.blue, Icons.person_outline),
                _statusTile('Perbaikan', _int(summary['maintenance_rooms']), Colors.red, Icons.build_outlined),
              ],
            ),
            const SizedBox(height: 4),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Keterisian operasional', style: TextStyle(fontWeight: FontWeight.w700)),
                        Text('${_double(summary['operational_occupancy_rate']).toStringAsFixed(1)}%'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: (_double(summary['operational_occupancy_rate']) / 100).clamp(0.0, 1.0).toDouble(),
                      minHeight: 10,
                      borderRadius: BorderRadius.circular(20),
                      color: primaryGreen,
                    ),
                    const SizedBox(height: 6),
                    Text(data['occupancy_note']?.toString() ?? '', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          _sectionTitle('Pendapatan per tipe kamar', subtitle: widget.compact ? null : data['revenue_note']?.toString()),
          _revenueChart(_list(data['revenue_by_room_type'])),
          const SizedBox(height: 12),
          _sectionTitle('Tipe kamar paling diminati', subtitle: 'Diurutkan berdasarkan jumlah permintaan booking pada periode terpilih.'),
          _popularityList(_list(data['popular_room_types'])),
          if (!widget.compact) ...[
            const SizedBox(height: 12),
            _sectionTitle(
              'Status permintaan booking',
              subtitle: 'Booking kedaluwarsa tetap tercatat sebagai permintaan, tetapi tidak dihitung sebagai penghuni yang terlambat membayar tagihan bulanan.',
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _statusTile('Berhasil dibayar', _int(summary['successful_bookings']), Colors.green, Icons.check_circle_outline),
                _statusTile('Menunggu verifikasi', _int(summary['pending_booking_requests']), Colors.indigo, Icons.hourglass_top_outlined),
                _statusTile('Belum mengajukan bayar', _int(summary['unpaid_booking_requests']), Colors.orange, Icons.payments_outlined),
                _statusTile('Booking kedaluwarsa', _int(summary['expired_booking_requests']), Colors.red, Icons.event_busy_outlined),
              ],
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  data['booking_status_note']?.toString() ?? 'Riwayat booking kedaluwarsa tetap dipertahankan dalam analitik penyewaan.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _sectionTitle('Kamar dengan permintaan tertinggi'),
            _popularityList(_list(data['popular_rooms']).map((row) => {
                  ...row,
                  'room_type': 'Kamar ${row['room_number']} • ${row['room_type']}',
                }).toList()),
            const SizedBox(height: 8),
            Text(data['duration_note']?.toString() ?? '', style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ],
    );
  }
}
