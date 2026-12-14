import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosan/core/helpers.dart';
import 'package:kosan/pages/auth/login_page.dart';
import 'package:kosan/widgets/workspace_page.dart';

void main() {
  test('checkout stays within the destination month and invalid dates are rejected', () {
    expect(addMonths(DateTime(2028, 1, 31), 1), DateTime(2028, 2, 29));
    expect(addMonths(DateTime(2027, 1, 31), 1), DateTime(2027, 2, 28));
    expect(parseDate('31/02/2027'), isNull);
    expect(formatRupiah(-100000), '-Rp 100.000');
  });

  for (final width in [320.0, 1280.0]) {
    testWidgets('login validation works at width $width', (tester) async {
      await tester.view.resetPhysicalSizeForTest(width);
      await tester.pumpWidget(const MaterialApp(home: LoginPage()));
      final submit = find.widgetWithText(FilledButton, 'Masuk');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();
      expect(
        find.text('Isi username atau email dan kata sandi Anda.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('dashboard navigation adapts at width $width', (tester) async {
      await tester.view.resetPhysicalSizeForTest(width);
      await tester.pumpWidget(
        MaterialApp(
          home: WorkspacePage(
            appBar: AppBar(title: const Text('Dashboard')),
            drawer: const Drawer(child: Text('Menu penghuni')),
            body: const Text('Kamar saya'),
          ),
        ),
      );
      if (width < 1120) {
        await tester.tap(find.byIcon(Icons.menu));
        await tester.pumpAndSettle();
      }
      expect(find.text('Menu penghuni'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

extension on TestFlutterView {
  Future<void> resetPhysicalSizeForTest(double width) async {
    devicePixelRatio = 1;
    physicalSize = Size(width, 720);
    addTearDown(resetPhysicalSize);
    addTearDown(resetDevicePixelRatio);
  }
}
