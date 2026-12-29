import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodie_core/foodie_core.dart';
import 'package:foodie_restaurant/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Displays loading state while the backend initializes', (
    tester,
  ) async {
    await tester.pumpWidget(
      RestaurantApp(connection: Completer<FoodieApi>().future),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('Validates the delivery ETA before dispatching', (tester) async {
    int? arrival;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                arrival = await showDialog<int>(
                  context: context,
                  builder: (_) => const ArrivalDialog(),
                );
              },
              child: const Text('Enter ETA'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Enter ETA'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '121');
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Enter 1 to 120 minutes'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '20');
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(arrival, 20);
  });
}
