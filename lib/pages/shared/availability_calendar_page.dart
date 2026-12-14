import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../services/api_service.dart';
import '../../widgets/workspace_page.dart';

class AvailabilityCalendarPage extends StatefulWidget {
  const AvailabilityCalendarPage({super.key});

  @override
  State<AvailabilityCalendarPage> createState() =>
      _AvailabilityCalendarPageState();
}

class _AvailabilityCalendarPageState extends State<AvailabilityCalendarPage> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selected = DateTime.now();
  Map<DateTime, Map<String, dynamic>> _days = {};
  bool _loading = true;
  String? _error;

  static const Map<String, Color> _statusColors = {
    'available': Colors.green,
    'booked': Colors.orange,
    'occupied': Colors.blue,
    'maintenance': Colors.red,
  };

  static const Map<String, String> _statusLabels = {
    'available': 'Tersedia',
    'booked': 'Dipesan',
    'occupied': 'Terisi',
    'maintenance': 'Perbaikan',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final query =
          '${_month.year}-${_month.month.toString().padLeft(2, '0')}';
      final response = await ApiService.get('availability?month=$query');
      final data = response['data'];
      final rows = data is Map && data['days'] is List
          ? data['days'] as List
          : const [];
      final map = <DateTime, Map<String, dynamic>>{};

      for (final raw in rows.whereType<Map>()) {
        final date = DateTime.tryParse((raw['date'] ?? '').toString());
        if (date != null) {
          map[DateTime(date.year, date.month, date.day)] =
              Map<String, dynamic>.from(raw);
        }
      }

      if (mounted) {
        setState(() => _days = map);
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _selected = DateTime(_month.year, _month.month, 1);
    });
    _load();
  }

  int _count(Map<String, dynamic>? data, String key) =>
      int.tryParse((data?[key] ?? 0).toString()) ?? 0;

  Color _statusColor(String status) =>
      _statusColors[status] ?? Colors.grey;

  String _statusLabel(String status) =>
      _statusLabels[status] ?? 'Tidak diketahui';

  List<Widget> _dayMarkers(Map<String, dynamic>? data) {
    if (data == null) return const [];

    final markers = <Widget>[];
    for (final entry in _statusColors.entries) {
      final count = _count(data, entry.key);
      if (count <= 0) continue;
      markers.add(
        Tooltip(
          message: '${_statusLabels[entry.key]}: $count kamar',
          child: Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: entry.value,
              shape: BoxShape.circle,
            ),
          ),
        ),
      );
    }
    return markers;
  }

  Widget _legend() => Wrap(
        spacing: 14,
        runSpacing: 8,
        children: _statusColors.entries.map((entry) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: entry.value,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                _statusLabels[entry.key]!,
                style: const TextStyle(fontSize: 12),
              ),
            ],
          );
        }).toList(),
      );

  Widget _selectedDaySummary(Map<String, dynamic>? data) {
    if (data == null) return const SizedBox.shrink();

    final total = _statusColors.keys.fold<int>(
      0,
      (sum, key) => sum + _count(data, key),
    );

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        ..._statusColors.entries.map((entry) {
          final count = _count(data, entry.key);
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: entry.value.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: entry.value.withValues(alpha: 0.25)),
            ),
            child: Text(
              '${_statusLabels[entry.key]} $count',
              style: TextStyle(
                color: entry.value,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        }),
        Chip(
          label: Text('Total $total kamar'),
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final firstWeekday = DateTime(_month.year, _month.month, 1).weekday % 7;
    final totalDays = DateTime(_month.year, _month.month + 1, 0).day;
    final cellCount = ((firstWeekday + totalDays + 6) ~/ 7) * 7;
    final selectedDate = DateTime(
      _selected.year,
      _selected.month,
      _selected.day,
    );
    final dayData = _days[selectedDate];
    final roomRows = dayData?['rooms'] is List
        ? (dayData!['rooms'] as List).whereType<Map>().toList()
        : <Map>[];

    return WorkspacePage(
      appBar: AppBar(
        title: const Text('Kalender Ketersediaan'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang kalender',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => _shiftMonth(-1),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Expanded(
                        child: Text(
                          monthLabel(_month),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => _shiftMonth(1),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(),
                    )
                  else if (_error != null)
                    Column(
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        TextButton.icon(
                          onPressed: _load,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Coba lagi'),
                        ),
                      ],
                    )
                  else ...[
                    Row(
                      children: [
                        for (final day in [
                          'Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'
                        ])
                          Expanded(
                            child: Center(
                              child: Text(
                                day,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: cellCount,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        mainAxisSpacing: 6,
                        crossAxisSpacing: 6,
                        childAspectRatio: 0.88,
                      ),
                      itemBuilder: (context, index) {
                        final dayNumber = index - firstWeekday + 1;
                        if (dayNumber < 1 || dayNumber > totalDays) {
                          return const SizedBox.shrink();
                        }

                        final date = DateTime(
                          _month.year,
                          _month.month,
                          dayNumber,
                        );
                        final data = _days[date];
                        final selected = date.year == _selected.year &&
                            date.month == _selected.month &&
                            date.day == _selected.day;
                        final counts = _statusColors.keys.fold<int>(
                          0,
                          (sum, key) => sum + _count(data, key),
                        );
                        final available = _count(data, 'available');

                        return InkWell(
                          onTap: () => setState(() => _selected = date),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 2,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? primaryGreen.withValues(alpha: 0.10)
                                  : Colors.transparent,
                              border: Border.all(
                                color: selected
                                    ? primaryGreen
                                    : Colors.grey.shade300,
                                width: selected ? 2 : 1,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '$dayNumber',
                                  style: TextStyle(
                                    fontWeight: selected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  spacing: 3,
                                  runSpacing: 3,
                                  children: _dayMarkers(data),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '$available/$counts',
                                  style: const TextStyle(
                                    fontSize: 9,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _legend(),
          const SizedBox(height: 18),
          Text(
            'Ringkasan ${_selected.day} ${monthLabel(_month)}',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          _selectedDaySummary(dayData),
          const SizedBox(height: 12),
          Text(
            'Daftar kamar pada ${_selected.day} ${monthLabel(_month)}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (roomRows.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Belum ada data kamar untuk tanggal ini.'),
              ),
            )
          else
            ...roomRows.map((room) {
              final status = (room['status'] ?? '').toString();
              final color = _statusColor(status);
              return Card(
                margin: const EdgeInsets.only(bottom: 7),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: color.withValues(alpha: 0.12),
                    child: Icon(
                      Icons.meeting_room_outlined,
                      color: color,
                    ),
                  ),
                  title: Text('Kamar ${room['number'] ?? '-'}'),
                  subtitle: Text((room['room_type'] ?? '').toString()),
                  trailing: Text(
                    _statusLabel(status),
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
