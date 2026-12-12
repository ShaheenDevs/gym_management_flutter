import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/ui/common/preference_tab_bar.dart';

void main() {
  testWidgets('showing tab icons extends below a stationary title', (
    tester,
  ) async {
    var showIcons = false;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => DefaultTabController(
            length: 2,
            child: Scaffold(
              appBar: AppBar(
                toolbarHeight: 48,
                title: const Text('Settings'),
                bottom: PreferenceTabBar(
                  showIcons: showIcons,
                  tabs: const [
                    PreferenceTab(label: 'General', icon: Icons.tune_rounded),
                    PreferenceTab(
                      label: 'Shortcuts',
                      icon: Icons.dashboard_rounded,
                    ),
                  ],
                ),
              ),
              body: Center(
                child: TextButton(
                  onPressed: () => setState(() => showIcons = !showIcons),
                  child: const Text('Toggle icons'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final titleCenterBefore = tester.getCenter(find.text('Settings')).dy;
    final appBarHeightBefore = tester.getSize(find.byType(AppBar)).height;

    await tester.tap(find.text('Toggle icons'));
    await tester.pumpAndSettle();

    expect(tester.getCenter(find.text('Settings')).dy, titleCenterBefore);
    expect(
      tester.getSize(find.byType(AppBar)).height,
      greaterThan(appBarHeightBefore),
    );
  });
}
