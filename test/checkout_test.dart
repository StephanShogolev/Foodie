import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodie/basket.dart';
import 'package:foodie/checkout_page.dart';
import 'package:foodie_core/foodie_core.dart';
import 'package:material_ui/material_ui.dart';

const venue = Venue(
  '1',
  'Basil Kitchen',
  'Italian',
  '1 Main St',
  20,
  399,
  null,
  null,
);
const dish = Dish('2', 'Pasta', '', 'Main', 1399, null, null, [], null);

void main() {
  test('Checkout contracts preserve the request shape and optional response fields', () {
    const details = CheckoutDetails(
      restaurantId: 'restaurant',
      items: [
        CheckoutLine(
          menuItemId: 'dish',
          quantity: 2,
          removedIngredients: ['Basil'],
        ),
      ],
      address: '1 Main Street',
      phone: '',
      courierNote: '',
      leaveAtDoor: false,
      utensils: 0,
    );
    expect(details.toRequestJson(checkoutKey: 'key'), {
      'checkoutKey': 'key',
      'restaurantId': 'restaurant',
      'items': [
        {
          'menuItemId': 'dish',
          'quantity': 2,
          'removedIngredients': ['Basil'],
        },
      ],
      'address': '1 Main Street',
      'phone': '',
      'courierNote': '',
      'leaveAtDoor': false,
      'utensils': 0,
    });
    final result = CheckoutResult.fromJson({
      'orderId': 'order',
      'amountCents': 1799,
      'currency': 'usd',
      'status': 'placed',
    });
    expect(result.status, OrderStatus.placed);
    expect(result.clientSecret, isNull);
    expect(result.awaitingWebhook, isNull);
  });

  test('Enforces line count, quantity, and utensil limits', () {
    final basket = Basket();
    addTearDown(basket.dispose);
    expect(() => basket.add(venue, dish, 21, {}), throwsRangeError);
    expect(basket.empty, isTrue);
    basket.add(venue, dish, 20, {});
    expect(() => basket.add(venue, dish, 1, {}), throwsStateError);
    for (var i = 0; i < 29; i++) {
      basket.add(venue, dish, 1, {'customization $i'});
    }
    expect(() => basket.add(venue, dish, 1, {'overflow'}), throwsStateError);
    expect(basket.lines.length, 30);
    expect(basket.lines.first.quantity, 20);
    basket.changeUtensils(21);
    expect(basket.utensils, 20);
  });

  testWidgets('Displays checkout rejection and renews only invalidated keys', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final basket = Basket()..add(venue, dish, 1, {});
    addTearDown(basket.dispose);
    final api = _CheckoutApi();
    await tester.pumpWidget(
      MaterialApp(
        home: CheckoutPage(api: api, basket: basket),
      ),
    );
    await tester.pumpAndSettle();
    final pay = find.text(r'Pay $17.98');
    await tester.tap(pay);
    await tester.pumpAndSettle();
    expect(find.text('Checkout is temporarily unavailable'), findsOneWidget);
    await tester.tap(pay);
    await tester.pumpAndSettle();
    expect(
      find.text('Checkout expired. Start a new checkout.'),
      findsOneWidget,
    );
    await tester.tap(pay);
    await tester.pumpAndSettle();
    expect(find.text('A menu item is unavailable.'), findsOneWidget);
    await tester.tap(pay);
    await tester.pumpAndSettle();
    expect(api.keys[0], api.keys[1]);
    expect(api.keys[2], isNot(api.keys[3]));
    expect(api.keys[1], isNot(api.keys[2]));
    expect(find.text('Your total changed'), findsOneWidget);
    expect(find.text(r'Pay $20.00'), findsOneWidget);
    await tester.tap(find.text('Go back'));
    await tester.pumpAndSettle();
    expect(basket.quantity, 1);
  });

  test('A change during a refresh is loaded afterwards', () async {
    final answers = [Completer<int>(), Completer<int>()];
    var calls = 0;
    final refresh = RetainedRefresh(() => answers[calls++].future);
    addTearDown(refresh.dispose);
    final first = refresh.refresh();
    final second = refresh.refresh();
    answers[0].complete(1);
    answers[1].complete(2);
    await Future.wait([first, second]);
    expect(calls, 2);
    expect(refresh.value, 2);
  });

  test('Refresh failures retain the previous response and recover', () async {
    var fail = false;
    final refresh = RetainedRefresh(() async {
      if (fail) throw StateError('offline');
      return 42;
    });
    addTearDown(refresh.dispose);
    await refresh.refresh();
    fail = true;
    await refresh.refresh();
    expect(refresh.value, 42);
    expect(refresh.failed, isTrue);
    fail = false;
    await refresh.refresh();
    expect(refresh.failed, isFalse);
  });
}

class _CheckoutApi implements FoodieApi {
  final keys = <String>[];

  @override
  Future<CustomerProfile?> profile() async =>
      const CustomerProfile(name: '', address: '1 Main Street');

  @override
  Future<CheckoutResult> beginCheckout(
    CheckoutDetails request, {
    required String checkoutKey,
  }) async {
    keys.add(checkoutKey);
    if (keys.length == 1) {
      throw const FunctionException(
        status: 503,
        details: {'error': 'Checkout is temporarily unavailable'},
      );
    }
    if (keys.length == 2) {
      throw const FunctionException(
        status: 409,
        details: {'error': 'Checkout expired. Start a new checkout.'},
      );
    }
    if (keys.length == 3) {
      throw const FunctionException(
        status: 422,
        details: {'error': 'A menu item is unavailable.'},
      );
    }
    return const CheckoutResult(
      orderId: '3',
      amountCents: 2000,
      currency: 'usd',
      clientSecret: 'test',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
