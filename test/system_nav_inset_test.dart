import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sort_sphere/app.dart';
import 'package:sort_sphere/services/app_services.dart';
import 'package:sort_sphere/services/storage/key_value_store.dart';

void main() {
  // Regression: with Android's 3-button navigation bar and no ad banner
  // loaded, the home bottom nav was drawn underneath the system bar.
  testWidgets('home bottom nav stays above the system navigation bar', (tester) async {
    const dpr = 3.0;
    const navBar = 48.0; // 3-button navigation bar height in logical px
    tester.view.physicalSize = const Size(360 * dpr, 760 * dpr);
    tester.view.devicePixelRatio = dpr;
    tester.view.padding = const FakeViewPadding(bottom: navBar * dpr, top: 24 * dpr);
    tester.view.viewPadding = const FakeViewPadding(bottom: navBar * dpr, top: 24 * dpr);
    addTearDown(tester.view.reset);

    final services = await AppServices.create(store: MemoryStore());
    await tester.pumpWidget(SortSphereApp(services: services));
    await tester.pump(const Duration(seconds: 1));
    if (find.text('CLAIM').evaluate().isNotEmpty) {
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pump(const Duration(milliseconds: 500));
    }

    final levels = tester.getRect(find.text('Levels'));
    expect(levels.bottom, lessThanOrEqualTo(760 - navBar), reason: 'nav label overlaps the system bar');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
