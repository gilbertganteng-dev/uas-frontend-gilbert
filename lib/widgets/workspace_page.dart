import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../services/db_sync.dart';

/// A readable content width for forms, plus persistent navigation on dashboards.
class WorkspacePage extends StatelessWidget {
  const WorkspacePage({
    super.key,
    required this.appBar,
    required this.body,
    this.drawer,
    this.floatingActionButton,
    this.maxWidth = 980,
  });

  final PreferredSizeWidget appBar;
  final Widget body;
  final Widget? drawer;
  final Widget? floatingActionButton;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final pinned = drawer != null && MediaQuery.sizeOf(context).width >= 1120;
    final content = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Column(
          children: [
            ValueListenableBuilder<bool>(
              valueListenable: DbSync.needsRefresh,
              builder: (context, stale, _) => stale
                  ? Material(
                      color: const Color(0xFFFFEAC3),
                      child: ListTile(
                        title: const Text('Data di layar perlu diperbarui.'),
                        trailing: TextButton(
                          onPressed: DbSync.refreshAfterWrite,
                          child: const Text('Muat ulang'),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
    return Scaffold(
      appBar: appBar,
      drawer: pinned ? null : drawer,
      floatingActionButton: floatingActionButton,
      body: pinned
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: 264, child: drawer),
                const VerticalDivider(width: 1),
                Expanded(child: content),
              ],
            )
          : content,
    );
  }
}

/// A geometric building elevation shared by the catalog and dashboards.
class StayBanner extends StatelessWidget {
  const StayBanner({
    super.key,
    required this.label,
    required this.title,
    this.detail,
    this.large = false,
  });
  final String label;
  final String title;
  final String? detail;
  final bool large;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: inkGreen,
      borderRadius: BorderRadius.circular(20),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        children: [
          Positioned(
            right: -15,
            bottom: -12,
            width: large ? 320 : 156,
            height: large ? 220 : 128,
            child: const ExcludeSemantics(child: CustomPaint(painter: _Facade())),
          ),
          Padding(
            padding: large ? const EdgeInsets.all(30) : const EdgeInsets.fromLTRB(22, 24, 82, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFFB6DDCE),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  title,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: large ? 43 : 29,
                    height: 1.12,
                    letterSpacing: -0.8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (detail != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      detail!,
                      style: const TextStyle(color: Color(0xFFD1E6DE)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _Facade extends CustomPainter {
  const _Facade();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 156, size.height / 128);
    final stroke = Paint()
      ..color = const Color(0xFF407366)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(
      const Offset(126, 19),
      13,
      Paint()..color = const Color(0xFFE2BC75),
    );
    final roof = Path()
      ..moveTo(23, 127)
      ..lineTo(23, 62)
      ..lineTo(86, 36)
      ..lineTo(148, 51)
      ..lineTo(148, 128);
    canvas.drawPath(roof, stroke);
    canvas.drawLine(const Offset(86, 36), const Offset(86, 128), stroke);
    for (int level = 0; level < 3; level++) {
      for (int bay = 0; bay < 3; bay++) {
        final x = 32.0 + 17 * bay;
        final y = 69.0 + 24 * level - 7 * bay;
        canvas.drawPath(
          Path()
            ..moveTo(x, y)
            ..relativeLineTo(9, -4)
            ..relativeLineTo(0, 12)
            ..relativeLineTo(-9, 4)
            ..close(),
          stroke,
        );
      }
      canvas.drawLine(
        Offset(96, 55.0 + level * 24),
        Offset(138, 65.0 + level * 24),
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_Facade oldDelegate) => false;
}
