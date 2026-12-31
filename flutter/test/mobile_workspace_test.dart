import 'package:flutter/material.dart';
import 'package:flutter_hbb/desktop/widgets/home_colors.dart';
import 'package:flutter_hbb/mobile/widgets/mobile_workspace.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('MobileNavBar switches tabs and respects reduced motion',
      (tester) async {
    var tapped = -1;
    Widget bar(int currentIndex, {bool reduced = false}) => MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: MaterialApp(
            home: Scaffold(
              bottomNavigationBar: MobileNavBar(
                currentIndex: currentIndex,
                onTap: (index) => tapped = index,
                items: const [
                  MobileNavBarItem(
                    label: 'Connection',
                    icon: Icon(Icons.connected_tv_rounded),
                  ),
                  MobileNavBarItem(
                    label: 'Share',
                    icon: Icon(Icons.mobile_screen_share_rounded),
                  ),
                  MobileNavBarItem(
                    label: 'Settings',
                    icon: Icon(Icons.settings_outlined),
                  ),
                ],
              ),
            ),
          ),
        );

    await tester.pumpWidget(bar(0));
    expect(find.text('Connection'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    expect(tapped, 2);

    await tester.pumpWidget(bar(2));
    await tester.pumpAndSettle();

    await tester.pumpWidget(bar(1, reduced: true));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('MobileNavBar supports dragging across tabs to select',
      (tester) async {
    var selected = 0;
    await tester.pumpWidget(MaterialApp(
      home: StatefulBuilder(
        builder: (context, setState) => Scaffold(
          bottomNavigationBar: MobileNavBar(
            currentIndex: selected,
            onTap: (index) => setState(() => selected = index),
            items: const [
              MobileNavBarItem(
                label: 'Connection',
                icon: Icon(Icons.connected_tv_rounded),
              ),
              MobileNavBarItem(
                label: 'Share',
                icon: Icon(Icons.mobile_screen_share_rounded),
              ),
              MobileNavBarItem(
                label: 'Settings',
                icon: Icon(Icons.settings_outlined),
              ),
            ],
          ),
        ),
      ),
    ));

    final start = tester.getCenter(find.text('Connection'));
    final end = tester.getCenter(find.text('Settings'));
    await tester.dragFrom(start, end - start);
    await tester.pumpAndSettle();
    expect(selected, 2);
  });

  testWidgets('MobileSurfaceCard adapts to light and dark HomeColors',
      (tester) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      late Color expected;
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: Builder(builder: (context) {
          expected = HomeColors.of(context).card;
          return const Scaffold(
            body: MobileSurfaceCard(child: Text('Card body')),
          );
        }),
      ));
      expect(find.text('Card body'), findsOneWidget);
      final container = tester.widget<Container>(find.descendant(
        of: find.byType(MobileSurfaceCard),
        matching: find.byType(Container),
      ));
      final decoration = container.decoration as BoxDecoration;
      expect(decoration.color, expected);
    }
  });

  testWidgets(
      'MobileRemoteToolbarStrip keeps controls reachable on narrow screens',
      (tester) async {
    var closed = false;
    var collapsed = false;
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(size: Size(320, 640)),
        child: Scaffold(
          bottomNavigationBar: MobileRemoteToolbarStrip(
            close: IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: () => closed = true,
            ),
            actions: List.generate(
              8,
              (i) => IconButton(
                icon: const Icon(Icons.tv_rounded),
                onPressed: () {},
              ),
            ),
            collapse: IconButton(
              icon: const Icon(Icons.expand_more_rounded),
              onPressed: () => collapsed = true,
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.tap(find.byIcon(Icons.expand_more_rounded));
    expect(closed, isTrue);
    expect(collapsed, isTrue);
  });
}
