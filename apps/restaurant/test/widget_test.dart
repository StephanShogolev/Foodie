import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodie_core/foodie_core.dart';
import 'package:foodie_restaurant/arrival_picker.dart';
import 'package:foodie_restaurant/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Displays loading state while the backend initializes', (
    tester,
  ) async {
    await tester.pumpWidget(
      RestaurantApp(connection: Completer<FoodieApi>().future),
    );
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
  });

  test('Counts the minutes until the chosen arrival time', () {
    final now = DateTime(2026, 5, 12, 23, 30);
    DateTime at(int hour, int minute) => DateTime(2026, 5, 12, hour, minute);
    expect(minutesUntil(at(23, 50), now), 20);
    expect(minutesUntil(at(0, 10), now), 40);
    expect(minutesUntil(at(1, 30), now), 120);
    expect(minutesUntil(at(1, 31), now), isNull);
    expect(minutesUntil(at(23, 30), now), isNull);
  });

  testWidgets('Asks for the arrival time before dispatching', (tester) async {
    int? arrival;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => arrival = await pickArrival(context),
              child: const Text('Enter ETA'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Enter ETA'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('In 30 minutes'));
    await tester.pumpAndSettle();
    expect(arrival, 30);
  });
}
