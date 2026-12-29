import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:foodie_core/foodie_core.dart';
import 'package:uuid/uuid.dart';

import 'account.dart';
import 'basket.dart';
import 'theme.dart';

const _stripeKey = String.fromEnvironment(
  'FOODIE_STRIPE_PUBLISHABLE_KEY',
  defaultValue: 'pk_test_51UoU1xHQZrloD9PfD2lzfFo60zwkRzmJIVkmfqq5h8wUxUI1uPXvSP2G39Awdu8YJ9DTevcD2ACMOMPe2Vi2ANGT00HMweY528',
);
const _successArt = 'assets/design/ff2463e1478a50b5.svg';

class CartPage extends StatelessWidget {
  const CartPage({required this.api, required this.basket, super.key});
  final FoodieApi api;
  final Basket basket;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: basket,
    builder: (context, _) => FoodFrame(
      footer: basket.empty
          ? null
          : FilledButton(
              onPressed: () async {
                if (api.userId == null) await open(context, AuthPage(api: api));
                if (context.mounted && api.userId != null) {
                  await open(context, CheckoutPage(api: api, basket: basket));
                }
              },
              child: const Text('Continue to checkout'),
            ),
      children: [
        title(context, 'Your cart'),
        if (basket.empty) const Glass(child: Text('Your cart is empty.')),
        if (basket.venue != null) section(context, basket.venue!.name),
        for (final line in basket.lines)
          Glass(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                section(context, line.dish.name),
                if (line.removed.isNotEmpty)
                  note('Without ${line.removed.join(', ')}'),
                Row(
                  children: [
                    Expanded(
                      child: Text(money(line.quantity * line.dish.price)),
                    ),
                    IconButton(
                      tooltip: line.quantity == 1
                          ? 'Remove dish'
                          : 'Remove one',
                      onPressed: () => basket.change(line, line.quantity - 1),
                      icon: Icon(
                        line.quantity == 1
                            ? Icons.delete_outline
                            : Icons.remove,
                      ),
                    ),
                    Text('${line.quantity}'),
                    IconButton(
                      tooltip: 'Add one',
                      onPressed: line.quantity == 20
                          ? null
                          : () => basket.change(line, line.quantity + 1),
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
              ],
            ),
          ),
        if (!basket.empty) ...[
          Glass(
            child: Row(
              children: [
                const Expanded(child: Text('Utensil sets')),
                IconButton(
                  tooltip: 'Remove utensil set',
                  onPressed: basket.utensils == 0
                      ? null
                      : () => basket.changeUtensils(basket.utensils - 1),
                  icon: const Icon(Icons.remove),
                ),
                Text('${basket.utensils}'),
                IconButton(
                  tooltip: 'Add utensil set',
                  onPressed: basket.utensils == 20
                      ? null
                      : () => basket.changeUtensils(basket.utensils + 1),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
          ),
          Glass(
            child: Column(
              children: [
                Pairs('Subtotal', money(basket.subtotal)),
                const Divider(),
                Pairs('Delivery', money(basket.fee)),
                const Divider(),
                Pairs('Total', money(basket.total)),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({required this.api, required this.basket, super.key});
  final FoodieApi api;
  final Basket basket;

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final form = GlobalKey<FormState>();
  final address = TextEditingController();
  final phone = TextEditingController();
  final courierNote = TextEditingController();
  bool leaveAtDoor = false;
  bool busy = false;
  String? message;
  String? _request;
  String? _checkoutKey;

  @override
  void initState() {
    super.initState();
    unawaited(_fillAddress());
  }

  Future<void> _fillAddress() async {
    try {
      final profile = await widget.api.profile();
      if (mounted && address.text.isEmpty && !busy) {
        address.text = profile?['delivery_address'] as String? ?? '';
      }
    } catch (_) {
      // Checkout can proceed with a manually entered address.
    }
  }

  @override
  void dispose() {
    address.dispose();
    phone.dispose();
    courierNote.dispose();
    super.dispose();
  }

  Future<void> pay() async {
    if (busy || !form.currentState!.validate()) return;
    if (kIsWeb ||
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform)) {
      setState(() => message = 'Open Foodie on iOS or Android to pay.');
      return;
    }
    final basket = widget.basket;
    final request = <String, dynamic>{
      'restaurantId': basket.venue!.id,
      'items': basket.lines.map((line) => line.toJson()).toList(),
      'address': address.text.trim(),
      'phone': phone.text.trim(),
      'courierNote': courierNote.text.trim(),
      'leaveAtDoor': leaveAtDoor,
      'utensils': basket.utensils,
    };
    final encoded = jsonEncode(request);
    if (_request != encoded) {
      _request = encoded;
      _checkoutKey = const Uuid().v4();
    }
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final result = await widget.api.beginCheckout({
        ...request,
        'checkoutKey': _checkoutKey,
      });
      if (!mounted) return;
      final orderId = result['orderId'] as String;
      final secret = result['clientSecret'] as String?;
      if (secret != null) {
        Stripe.publishableKey = _stripeKey;
        await Stripe.instance.applySettings();
        await Stripe.instance.initPaymentSheet(
          paymentSheetParameters: SetupPaymentSheetParameters(
            paymentIntentClientSecret: secret,
            merchantDisplayName: 'Foodie',
            appearance: const PaymentSheetAppearance(
              colors: PaymentSheetAppearanceColors(primary: brand),
            ),
          ),
        );
        if (!mounted) return;
        await Stripe.instance.presentPaymentSheet();
      }
      Order? paid;
      for (var attempt = 0; attempt < 6 && mounted; attempt++) {
        try {
          paid = await widget.api.order(orderId);
          if (paid?.status != null) break;
        } catch (_) {
          // Keep the paid order accessible while the connection recovers.
        }
        await Future<void>.delayed(const Duration(milliseconds: 450));
      }
      if (!mounted) return;
      basket.clear();
      final Widget destination =
          paid?.status != null && !paid!.status!.exception
          ? PaymentSuccessPage(api: widget.api, order: paid)
          : TrackingPage(api: widget.api, orderId: orderId);
      Navigator.of(context).pushAndRemoveUntil<void>(
        MaterialPageRoute(builder: (_) => destination),
        (route) => route.isFirst,
      );
    } on StripeException catch (error) {
      if (mounted && error.error.code != FailureCode.Canceled) {
        setState(
          () => message =
              error.error.localizedMessage ?? 'Payment couldn’t be completed.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => message = 'Couldn’t complete checkout. Try again to resume the same payment.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: FoodFrame(
      footer: FilledButton(
        onPressed: busy ? null : pay,
        child: Text(busy ? 'Processing…' : 'Pay ${money(widget.basket.total)}'),
      ),
      children: [
        title(context, 'Checkout'),
        section(context, 'Delivery details'),
        Glass(
          child: Form(
            key: form,
            child: Column(
              children: [
                TextFormField(
                  controller: address,
                  enabled: !busy,
                  maxLength: 240,
                  keyboardType: TextInputType.streetAddress,
                  autofillHints: const [AutofillHints.fullStreetAddress],
                  decoration: const InputDecoration(
                    labelText: 'Delivery address',
                  ),
                  validator: (value) => (value ?? '').trim().length < 4
                      ? 'Enter a delivery address'
                      : null,
                ),
                TextFormField(
                  controller: phone,
                  enabled: !busy,
                  maxLength: 32,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  decoration: const InputDecoration(labelText: 'Phone number'),
                ),
                TextFormField(
                  controller: courierNote,
                  enabled: !busy,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    labelText: 'Note for the courier',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Leave at the door'),
                  value: leaveAtDoor,
                  onChanged: busy
                      ? null
                      : (value) => setState(() => leaveAtDoor = value),
                ),
              ],
            ),
          ),
        ),
        section(context, 'Payment'),
        const Glass(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.credit_card),
            title: Text('Credit or debit card'),
            subtitle: Text('Stripe test mode'),
          ),
        ),
        Glass(child: Pairs('Total', money(widget.basket.total))),
        if (message != null) Glass(child: Text(message!)),
      ],
    ),
  );
}

class PaymentSuccessPage extends StatelessWidget {
  const PaymentSuccessPage({required this.api, required this.order, super.key});
  final FoodieApi api;
  final Order order;

  @override
  Widget build(BuildContext context) => FoodFrame(
    footer: FilledButton(
      onPressed: () => Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute(
          builder: (_) => TrackingPage(api: api, orderId: order.id),
        ),
      ),
      child: const Text('Track my order'),
    ),
    children: [
      const SizedBox(height: 32),
      TweenAnimationBuilder<double>(
        tween: Tween(begin: .25, end: 1),
        duration: const Duration(milliseconds: 720),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) => Opacity(
          opacity: value,
          child: Transform.scale(scale: value, child: child),
        ),
        child: Center(
          child: SvgPicture.asset(
            _successArt,
            width: 265,
            semanticsLabel: 'Payment confirmed',
          ),
        ),
      ),
      Text(
        'Payment successful',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineLarge,
      ),
      Text(
        'Order #${order.number} · ${money(order.total)}',
        textAlign: TextAlign.center,
      ),
    ],
  );
}

class OrderHistoryPage extends StatefulWidget {
  const OrderHistoryPage({required this.api, super.key});
  final FoodieApi api;

  @override
  State<OrderHistoryPage> createState() => _OrderHistoryPageState();
}

class _OrderHistoryPageState extends State<OrderHistoryPage> {
  late Future<List<Order>> orders = widget.api.customerOrders();

  void refresh() => setState(() => orders = widget.api.customerOrders());

  @override
  Widget build(BuildContext context) => FoodFrame(
    actions: [
      RoundAction(
        icon: const Icon(Icons.refresh),
        label: 'Refresh orders',
        onTap: refresh,
      ),
    ],
    children: [
      title(context, 'Your orders'),
      FutureBuilder(
        future: orders,
        builder: (context, snapshot) {
          if (snapshot.hasError) return failure(refresh);
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.data!.isEmpty) {
            return const Glass(child: Text('You haven’t placed an order yet.'));
          }
          return Column(
            children: [
              for (final order in snapshot.data!)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Glass(
                    onTap: () async {
                      await open(
                        context,
                        TrackingPage(api: widget.api, orderId: order.id),
                      );
                      if (mounted) refresh();
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Pairs('Order #${order.number}', money(order.total)),
                        Text(order.venueName),
                        note(order.status?.label ?? 'Awaiting payment'),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );
}

class TrackingPage extends StatefulWidget {
  const TrackingPage({required this.api, required this.orderId, super.key});
  final FoodieApi api;
  final String orderId;

  @override
  State<TrackingPage> createState() => _TrackingPageState();
}

class _TrackingPageState extends State<TrackingPage> {
  late Future<(Order?, List<Status>)> data;
  StreamSubscription<List<RowData>>? updates;
  Timer? retry;
  bool busy = false;

  Future<(Order?, List<Status>)> _load() async {
    final order = await widget.api.order(widget.orderId);
    final history = order == null
        ? <Status>[]
        : await widget.api.orderHistory(order.id);
    return (order, history);
  }

  @override
  void initState() {
    super.initState();
    data = _load();
    updates = widget.api
        .orderChanges(widget.orderId)
        .listen((_) => refresh(), onError: (Object _) {});
    retry = Timer.periodic(const Duration(seconds: 15), (_) => refresh());
  }

  void refresh() {
    if (mounted) setState(() => data = _load());
  }

  @override
  void dispose() {
    updates?.cancel();
    retry?.cancel();
    super.dispose();
  }

  Future<void> cancel(Order order) async {
    final confirmation = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel this order?'),
        content: const Text(
          'We’ll start a refund if the order can still be canceled.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep order'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel order'),
          ),
        ],
      ),
    );
    if (confirmation != true || !mounted) return;
    setState(() => busy = true);
    try {
      await widget.api.advance(order, Status.canceled);
    } catch (_) {
      if (mounted) {
        alert(
          context,
          'Couldn’t cancel the order. The status may have changed.',
        );
      }
    } finally {
      if (mounted) {
        busy = false;
        refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) => FoodFrame(
    actions: [
      RoundAction(
        icon: const Icon(Icons.refresh),
        label: 'Refresh order',
        onTap: refresh,
      ),
    ],
    children: [
      title(context, 'Order tracking'),
      FutureBuilder(
        future: data,
        builder: (context, snapshot) {
          if (snapshot.hasError) return failure(refresh);
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final (order, history) = snapshot.data!;
          if (order == null) {
            return const Glass(child: Text('This order couldn’t be found.'));
          }
          final status = order.status;
          final eta = order.eta;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Glass(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Pairs('Order #${order.number}', money(order.total)),
                    Text(order.venueName),
                    const Divider(),
                    section(
                      context,
                      status?.label ?? 'Awaiting payment confirmation',
                    ),
                    note(
                      status?.message ??
                          'This page will update once Stripe confirms payment.',
                    ),
                    if (eta != null && status == Status.out)
                      Text(
                        'Estimated arrival ${TimeOfDay.fromDateTime(eta.toLocal()).format(context)}',
                      ),
                    if (order.payment == 'refund_pending')
                      const Text('Refund in progress'),
                    if (order.payment == 'refunded')
                      const Text('Refund issued'),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Glass(
                child: Column(
                  children: [
                    for (final stage in Status.delivery)
                      _Stage(
                        stage,
                        active: stage == status,
                        reached:
                            history.contains(stage) ||
                            (status != null &&
                                !status.exception &&
                                stage.index < status.index),
                      ),
                    if (status?.exception == true)
                      _Stage(status!, active: true, reached: false),
                  ],
                ),
              ),
              if (order.address.isNotEmpty) ...[
                const SizedBox(height: 12),
                Glass(child: Text(order.address)),
              ],
              if (status?.canCancel == true)
                TextButton(
                  onPressed: busy ? null : () => cancel(order),
                  child: const Text('Cancel order'),
                ),
            ],
          );
        },
      ),
    ],
  );
}

class _Stage extends StatelessWidget {
  const _Stage(this.stage, {required this.active, required this.reached});
  final Status stage;
  final bool active;
  final bool reached;

  @override
  Widget build(BuildContext context) {
    final marker = stage == Status.rejected
        ? 'ed7d8cb52e2de555.svg'
        : stage == Status.canceled
        ? '871b8cd433c7bdbc.svg'
        : active
        ? '9d9032c1593c4083.svg'
        : reached
        ? 'd8723c4bb03cf1ca.svg'
        : '1e73c6c95fab1a18.svg';
    return ListTile(
      dense: true,
      minTileHeight: 40,
      contentPadding: EdgeInsets.zero,
      leading: SizedBox.square(dimension: 22, child: DesignIcon(marker)),
      title: Text(
        stage.label,
        style: TextStyle(
          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          color: stage.exception
              ? danger
              : active || reached
              ? brand
              : muted,
        ),
      ),
      selected: active,
    );
  }
}
