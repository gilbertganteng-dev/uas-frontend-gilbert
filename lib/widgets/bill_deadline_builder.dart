import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../models/models.dart';

/// Updates the view at its next cutoff and when returning to a background tab.
class BillDeadlineBuilder extends StatefulWidget {
  const BillDeadlineBuilder({
    super.key,
    required this.bills,
    required this.builder,
  });

  final Iterable<IuranData> bills;
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<BillDeadlineBuilder> createState() => _BillDeadlineBuilderState();
}

class _BillDeadlineBuilderState extends State<BillDeadlineBuilder>
    with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _schedule();
  }

  @override
  void didUpdateWidget(BillDeadlineBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    final now = clock.now();
    DateTime? next;
    for (final bill in widget.bills) {
      if (!bill.outstanding) continue;
      final date = bill.dashboardCutoff;
      if (date != null &&
          date.isAfter(now) &&
          (next == null || date.isBefore(next))) {
        next = date;
      }
    }
    if (next == null) return;
    final delay = next.difference(now);
    // Browsers limit very long timeouts; recheck distant bills once per day.
    const day = Duration(days: 1);
    _timer = Timer(delay > day ? day : delay, _refresh);
  }

  void _refresh() {
    if (mounted) setState(_schedule);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, clock.now());
}
