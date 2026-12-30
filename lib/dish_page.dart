import 'package:material_ui/material_ui.dart';
import 'package:foodie_core/foodie_core.dart';

import 'food_widgets.dart';
import 'basket.dart';
import 'catalog_widgets.dart';

class DishPage extends StatefulWidget {
  const DishPage({
    required this.venue,
    required this.dish,
    required this.basket,
    super.key,
  });
  final Venue venue;
  final Dish dish;
  final Basket basket;
  @override
  State<DishPage> createState() => _DishPageState();
}

class _DishPageState extends State<DishPage> {
  int count = 1;
  final removed = <String>{};
  Future<void> add() async {
    final basket = widget.basket;
    if (!basket.empty && basket.venue?.id != widget.venue.id) {
      final replace = await showFoodAlert<bool>(
        context,
        title: 'Start a new cart?',
        message: 'A cart can contain dishes from one restaurant at a time.',
        choices: const [
          Choice('Keep cart', false),
          Choice('Replace cart', true),
        ],
      );
      if (!mounted || replace != true) return;
    }
    try {
      basket.add(widget.venue, widget.dish, count, removed);
      Haptics.success();
      if (mounted) Navigator.pop(context);
    } on StateError catch (e) {
      if (mounted) alert(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dish = widget.dish;
    return AppFrame(
      tone: venueTone(widget.venue),
      footer: Row(
        spacing: 12,
        children: [
          QuantityStepper(
            value: count,
            min: 1,
            background: card,
            onChange: (v) => setState(() => count = v),
          ),
          Expanded(
            child: FilledButton(
              onPressed: add,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Add to cart · ${money(count * dish.price)}'),
              ),
            ),
          ),
        ],
      ),
      children: [
        FoodPhoto(source: dish.image, seed: dish.id, height: 260, radius: 28),
        PageTitle(
          dish.name,
          note: dish.nutrition.isEmpty ? null : dish.nutrition,
        ),
        if (dish.details.isNotEmpty) Text(dish.details),
        if (dish.ingredients.isNotEmpty)
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitle('Remove ingredients'),
                const SizedBox(height: 2),
                const Text(
                  'Tap anything you want left out.',
                  style: TextStyle(color: muted),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final ingredient in dish.ingredients)
                      _IngredientChip(
                        label: ingredient,
                        removed: removed.contains(ingredient),
                        onTap: () {
                          Haptics.select();
                          setState(() {
                            if (!removed.remove(ingredient)) {
                              removed.add(ingredient);
                            }
                          });
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// An ingredient that is in the dish until it is tapped out.
class _IngredientChip extends StatelessWidget {
  const _IngredientChip({
    required this.label,
    required this.removed,
    required this.onTap,
  });
  final String label;
  final bool removed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: removed ? '$label, removed' : '$label, included',
    excludeSemantics: true,
    button: true,
    onTap: onTap,
    child: Pressable(
      onTap: onTap,
      radius: 22,
      color: removed ? rose : lime,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 7,
            children: [
              FoodIcon(
                removed ? FoodIcons.close : FoodIcons.check,
                size: 18,
                color: removed ? danger : brand,
              ),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    color: removed ? danger : brand,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    decoration: removed ? TextDecoration.lineThrough : null,
                    decorationColor: danger,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
