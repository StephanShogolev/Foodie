import 'package:foodie_core/foodie_core.dart';
import 'package:material_ui/material_ui.dart';

import 'food_widgets.dart';
import 'tracking_page.dart';

class PaymentSuccessPage extends StatefulWidget {
  const PaymentSuccessPage({required this.api, required this.order, super.key});
  final FoodieApi api;
  final Order order;

  @override
  State<PaymentSuccessPage> createState() => _PaymentSuccessPageState();
}

class _PaymentSuccessPageState extends State<PaymentSuccessPage> {
  Order get order => widget.order;

  @override
  void initState() {
    super.initState();
    Haptics.success();
  }

  @override
  Widget build(BuildContext context) => AppFrame(
    tone: Tone.mint,
    footer: FilledButton(
      onPressed: () => Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute(
          builder: (_) => TrackingPage(api: widget.api, orderId: order.id),
        ),
      ),
      child: const Text('Track my order'),
    ),
    children: [
      const SizedBox(height: 24),
      const Center(child: AnimatedCheck(label: 'Payment confirmed')),
      Text(
        'Payment successful',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineLarge,
      ),
      if (order.venueName.isNotEmpty)
        Text(
          'We sent your order to ${order.venueName}.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: muted),
        ),
      const SizedBox(height: 8),
      Receipt(
        children: [Pairs('Order #${order.number}', money(order.total))],
      ),
    ],
  );
}
