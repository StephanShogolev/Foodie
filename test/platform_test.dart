import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodie_ui/foodie_ui.dart';
import 'package:material_ui/material_ui.dart';

const tabs = [
  FoodTab(
    label: 'Home',
    icon: FoodIcons.home,
    selectedIcon: FoodIcons.homeFilled,
    tone: Tone.lime,
    motion: TabMotion.hop,
  ),
  FoodTab(
    label: 'Orders',
    icon: FoodIcons.receipt,
    selectedIcon: FoodIcons.receiptFilled,
    tone: Tone.butter,
    motion: TabMotion.print,
  ),
];

Widget app(
  Widget home, {
  TargetPlatform platform = TargetPlatform.android,
  bool still = false,
}) => MaterialApp(
  theme: foodieTheme().copyWith(platform: platform),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: still),
    child: child!,
  ),
  home: home,
);

Widget shell() => TabShell(
  tabs: tabs,
  builder: (context, index, visits) => AppFrame(
    children: [
      PageTitle('Page $index'),
      Text('visit $visits'),
      const SizedBox(height: 1600),
    ],
  ),
);

double marker(WidgetTester tester) =>
    tester.getCenter(find.byKey(const ValueKey('tab marker'))).dx;

void main() {
  Finder tab(String label) => find.descendant(
    of: find.byType(FoodNavBar),
    matching: find.text(label),
  );

  testWidgets('Tabs respond to touch, keep state and scroll back to the top', (
    tester,
  ) async {
    await tester.pumpWidget(app(shell()));
    await tester.pumpAndSettle();
    final start = marker(tester);
    await tester.drag(find.text('visit 1'), const Offset(0, -400));
    await tester.pumpAndSettle();
    double pixels() => tester
        .widget<PrimaryScrollController>(
          find
              .ancestor(
                of: find.byType(CustomScrollView).first,
                matching: find.byType(PrimaryScrollController),
              )
              .first,
        )
        .controller!
        .offset;
    final kept = pixels();
    expect(kept, greaterThan(200));

    await tester.tap(tab('Orders'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(marker(tester), greaterThan(start));
    await tester.pumpAndSettle();
    expect(find.text('Page 1'), findsOneWidget);

    await tester.tap(tab('Home'));
    await tester.pumpAndSettle();
    expect(marker(tester), start);
    expect(pixels(), kept);
    await tester.tap(tab('Home'));
    await tester.pumpAndSettle();
    expect(pixels(), 0);
  });

  testWidgets('Tabs can be reached and chosen with a keyboard', (tester) async {
    await tester.pumpWidget(app(shell()));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Page 1'), findsOneWidget);
  });

  testWidgets('Reduced motion moves the marker at once', (tester) async {
    await tester.pumpWidget(app(shell(), still: true));
    await tester.pumpAndSettle();
    final start = marker(tester);
    await tester.tap(tab('Orders'));
    await tester.pump();
    await tester.pump();
    final moved = marker(tester);
    expect(moved, greaterThan(start));
    await tester.pumpAndSettle();
    expect(marker(tester), moved);
  });

  testWidgets('The system back gesture returns to the first tab', (
    tester,
  ) async {
    await tester.pumpWidget(app(shell()));
    await tester.tap(tab('Orders'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Page 0'), findsOneWidget);
  });

  testWidgets('The large title hands over to the bar and back', (tester) async {
    await tester.pumpWidget(app(shell()));
    await tester.pumpAndSettle();
    expect(find.text('Page 0'), findsOneWidget);
    await tester.drag(find.text('visit 1'), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('Page 0'), findsNWidgets(2));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 900));
    await tester.pumpAndSettle();
    expect(find.text('Page 0'), findsOneWidget);
  });

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    final apple = platform == TargetPlatform.iOS;
    testWidgets('Back, alerts and sheets follow ${platform.name}', (
      tester,
    ) async {
      bool? answer;
      await tester.pumpWidget(
        app(
          platform: platform,
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AppFrame(
                      children: [
                        Builder(
                          builder: (context) => TextButton(
                            onPressed: () async =>
                                answer = await showFoodActions<bool>(
                                  context,
                                  title: 'Remove?',
                                  choices: const [
                                    Choice('Remove', true, destructive: true),
                                  ],
                                ),
                            child: const Text('Ask'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final back = tester.widget<RoundAction>(
        find.ancestor(
          of: find.byTooltip('Back'),
          matching: find.byType(RoundAction),
        ),
      );
      expect(back.icon, apple ? FoodIcons.backIos : FoodIcons.backAndroid);
      await tester.tap(find.text('Ask'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), apple ? findsNothing : findsOneWidget);
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(answer, isTrue);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Open'), findsOneWidget);
    });
  }

  testWidgets('The loading screen waits, then uncovers the page once', (
    tester,
  ) async {
    Widget launch(bool ready) => app(
      LaunchScreen(
        ready: ready,
        child: ready ? const Scaffold(body: Text('Inside')) : null,
      ),
    );
    await tester.pumpWidget(launch(false));
    await tester.pump(const Duration(seconds: 4));
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
    await tester.pumpWidget(launch(true));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Loading'), findsNothing);
    expect(find.text('Inside'), findsOneWidget);
  });

  testWidgets('The folded row returns when the page gets shorter', (
    tester,
  ) async {
    final long = ValueNotifier(true);
    addTearDown(long.dispose);
    await tester.pumpWidget(
      app(
        ValueListenableBuilder(
          valueListenable: long,
          builder: (context, value, _) => AppFrame(
            below: const Text('Address'),
            onRefresh: () async {},
            children: [
              const Text('Top'),
              SizedBox(height: value ? 1600 : 40),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final open = tester.getSize(find.byType(Awning)).height;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(Awning)).height, lessThan(open));
    long.value = false;
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(Awning)).height, open);
  });
}
