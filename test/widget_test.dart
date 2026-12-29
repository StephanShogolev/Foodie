import 'package:flutter_test/flutter_test.dart';
import 'package:foodie/basket.dart';
import 'package:foodie/orders.dart';
import 'package:foodie/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:foodie_core/foodie_core.dart';

void main() {
  test(
    'Maps all nine persisted order statuses and follows the delivery sequence',
    () {
      const codes = [
        'placed',
        'accepted',
        'preparing',
        'ready',
        'waiting_for_delivery_person',
        'out_for_delivery',
        'delivered',
        'rejected',
        'canceled',
      ];
      expect(codes.map(Status.parse), Status.values);
      expect(
        Status.values.map((status) => status.wireStatus),
        OrderStatus.values,
      );
      expect(
        Status.delivery.take(6).map((status) => status.next),
        Status.delivery.skip(1),
      );
      expect(Status.values.where((status) => status.canCancel), [
        Status.placed,
        Status.accepted,
      ]);
      expect(Status.values.where((status) => status.terminal), [
        Status.delivered,
        Status.rejected,
        Status.canceled,
      ]);
    },
  );

  testWidgets('Renders the payment success artwork and tracking action', (
    tester,
  ) async {
    final api = _OrdersApi(Status.placed);
    final order = await tester.runAsync(() => api.order('sample'));
    await tester.pumpWidget(
      MaterialApp(
        theme: foodieTheme(),
        home: PaymentSuccessPage(api: api, order: order!),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Payment successful'), findsOneWidget);
    expect(find.text('Track my order'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final status in Status.values) {
    testWidgets('Displays the ${status.label} state in customer tracking', (
      tester,
    ) async {
      final api = _OrdersApi(status);
      await tester.pumpWidget(
        MaterialApp(
          theme: foodieTheme(),
          home: TrackingPage(api: api, orderId: 'sample'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(status.message), findsOneWidget);
      if (status.canCancel) {
        await tester.scrollUntilVisible(find.text('Cancel order'), 120);
        expect(find.text('Cancel order'), findsOneWidget);
      } else {
        expect(find.text('Cancel order'), findsNothing);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  test('Combines matching customizations and charges delivery once', () {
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
    const dish = Dish('2', 'Pasta', '', 'Main', 1399, null, null, [
      'Basil',
      'Cheese',
    ], null);
    final basket = Basket();
    addTearDown(basket.dispose);
    basket.add(venue, dish, 1, {'Basil', 'Cheese'});
    basket.add(venue, dish, 2, {'Cheese', 'Basil'});
    basket.add(venue, dish, 1, {});
    expect(basket.lines.length, 2);
    expect(basket.quantity, 4);
    expect(basket.total, 5995);
    expect(basket.lines.first.toCheckoutLine().toJson(), {
      'menuItemId': '2',
      'quantity': 3,
      'removedIngredients': ['Basil', 'Cheese'],
    });
    basket.change(basket.lines.first, 0);
    basket.change(basket.lines.first, 0);
    expect(basket.total, 0);
  });
}

class _OrdersApi implements FoodieApi {
  _OrdersApi(this.status);
  final Status status;

  @override
  Future<Order> order(String id) async => Order(
    id: id,
    number: 12,
    status: status,
    payment: PaymentState.paid,
    total: 1799,
    address: '1 Main St',
    note: '',
    phone: '',
    leaveAtDoor: false,
    utensils: 0,
    created: DateTime.utc(2026),
    eta: null,
    venueName: 'Basil Kitchen',
  );

  @override
  Stream<void> orderChanges(String id) => const Stream.empty();

  @override
  Future<List<Status>> orderHistory(String id) async => [Status.placed, status];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
