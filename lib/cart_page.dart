import 'package:material_ui/material_ui.dart';
import 'package:foodie_core/foodie_core.dart';

import 'food_widgets.dart';
import 'catalog_widgets.dart';
import 'account.dart';
import 'basket.dart';
import 'checkout_page.dart';

class CartPage extends StatelessWidget {
  const CartPage({required this.api, required this.basket, super.key});
  final FoodieApi api;
  final Basket basket;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: basket,
    builder: (context, _) => AppFrame(
      tone: switch (basket.venue) {
        final venue? => venueTone(venue),
        null => null,
      },
      footer: basket.empty
          ? null
          : FilledButton(
              onPressed: () async {
                if (api.userId == null) await open(context, AuthPage(api: api));
                if (context.mounted && api.userId != null) {
                  await open(context, CheckoutPage(api: api, basket: basket));
                }
              },
              child: const Text(
                'Continue to checkout',
                textAlign: TextAlign.center,
              ),
            ),
      children: [
        PageTitle('Your cart', note: basket.venue?.name),
        if (basket.empty)
          EmptyState(
            seed: 'cart',
            message: 'Your cart is empty.',
            action: 'Find something to eat',
            onAction: () => Navigator.maybePop(context),
          )
        else ...[
          Panel(
            child: Column(
              children: [
                for (final (index, line) in basket.lines.indexed) ...[
                  if (index > 0) const Divider(),
                  _CartLine(basket: basket, line: line),
                ],
              ],
            ),
          ),
          Panel(
            padding: const EdgeInsets.fromLTRB(18, 10, 10, 10),
            child: Row(
              children: [
                const FoodIcon(FoodIcons.kitchen),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Utensil sets',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                QuantityStepper(
                  value: basket.utensils,
                  decreaseLabel: 'Remove utensil set',
                  increaseLabel: 'Add utensil set',
                  onChange: basket.changeUtensils,
                ),
              ],
            ),
          ),
          Receipt(
            children: [
              Pairs('Subtotal', money(basket.subtotal)),
              const SizedBox(height: 10),
              Pairs('Delivery', money(basket.fee)),
              const Divider(),
              Pairs('Total', money(basket.total), strong: true),
            ],
          ),
        ],
      ],
    ),
  );
}

class _CartLine extends StatelessWidget {
  const _CartLine({required this.basket, required this.line});
  final Basket basket;
  final BasketLine line;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 68,
        child: FoodPhoto(
          source: line.dish.image,
          seed: line.dish.id,
          height: 68,
        ),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(line.dish.name, style: Theme.of(context).textTheme.titleMedium),
            if (line.removed.isNotEmpty)
              Text(
                'Without ${line.removed.join(', ')}',
                style: const TextStyle(color: danger, fontSize: 14),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      money(line.quantity * line.dish.price),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                QuantityStepper(
                  value: line.quantity,
                  removesAtMinimum: true,
                  decreaseLabel: line.quantity == 1
                      ? 'Remove dish'
                      : 'Remove one',
                  increaseLabel: 'Add one',
                  onChange: (value) => basket.change(line, value),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}
