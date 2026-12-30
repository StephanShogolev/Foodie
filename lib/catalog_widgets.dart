import 'package:foodie_core/foodie_core.dart';
import 'package:material_ui/material_ui.dart';

import 'basket.dart';
import 'food_widgets.dart';

String deliveryFee(int cents) =>
    cents == 0 ? 'Free delivery' : '${money(cents)} delivery';

/// A restaurant wears the color of its cuisine, from its card to the cart.
Tone venueTone(Venue venue) =>
    Tone.of(venue.cuisine.isEmpty ? venue.name : venue.cuisine);

/// Restaurants with a photo get a full-width card. The others get a compact
/// row with their own plate pattern.
class VenueCard extends StatelessWidget {
  const VenueCard({
    required this.venue,
    required this.onTap,
    this.trailing,
    this.compact = false,
    super.key,
  });
  final Venue venue;
  final VoidCallback onTap;
  final Widget? trailing;

  /// Keeps the small row even when there is a photo.
  final bool compact;

  @override
  Widget build(BuildContext context) =>
      venue.image == null || compact ? _row(context) : _photo(context);

  Widget _details(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        venue.name,
        style: Theme.of(context).textTheme.titleLarge,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      const SizedBox(height: 2),
      Text(
        venue.cuisine.isEmpty ? 'Restaurant' : venue.cuisine,
        style: const TextStyle(color: muted),
      ),
    ],
  );

  Widget _photo(BuildContext context) => Panel(
    onTap: onTap,
    padding: const EdgeInsets.all(10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            FoodPhoto(
              source: venue.image,
              seed: venue.id,
              tone: venueTone(venue),
              height: 178,
            ),
            Positioned(
              left: 10,
              bottom: 10,
              child: Tag(
                '${venue.minutes} min',
                icon: FoodIcons.clock,
                color: venueTone(venue).field,
              ),
            ),
            if (trailing case final trailing?)
              Positioned(top: 8, right: 8, child: trailing),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: _details(context)),
              const SizedBox(width: 12),
              Text(
                deliveryFee(venue.fee),
                style: const TextStyle(color: muted, fontSize: 14),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _row(BuildContext context) => Panel(
    onTap: onTap,
    padding: const EdgeInsets.all(10),
    child: Row(
      children: [
        SizedBox(
          width: 92,
          child: FoodPhoto(
            source: venue.image,
            seed: venue.id,
            tone: venueTone(venue),
            height: 92,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _details(context),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Tag(
                    '${venue.minutes} min',
                    icon: FoodIcons.clock,
                    color: venueTone(venue).field,
                  ),
                  Text(
                    deliveryFee(venue.fee),
                    style: const TextStyle(color: muted, fontSize: 14),
                  ),
                ],
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class FoodPhoto extends StatelessWidget {
  const FoodPhoto({
    required this.seed,
    required this.height,
    this.source,
    this.radius = 14,
    this.tone,
    super.key,
  });
  final String? source;

  /// Picks the pattern shown when there is no photo.
  final String seed;
  final Tone? tone;
  final double height, radius;

  @override
  Widget build(BuildContext context) {
    final fallback = PlatePattern(seed: seed, tone: tone);
    final uri = Uri.tryParse(source ?? '');
    final bundled =
        source != null &&
        RegExp(r'^assets/design/[a-zA-Z0-9_-]+\.(png|jpg|webp)$')
            .hasMatch(source!);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final cacheWidth =
                (constraints.maxWidth * MediaQuery.devicePixelRatioOf(context))
                    .clamp(1.0, 1440.0)
                    .round();
            final path = source;
            if (uri?.scheme == 'https' && uri!.host.isNotEmpty) {
              return Image.network(
                uri.toString(),
                fit: BoxFit.cover,
                cacheWidth: cacheWidth,
                frameBuilder: _fadeIn,
                errorBuilder: (_, _, _) => fallback,
              );
            }
            if (bundled && path != null) {
              return Image.asset(
                path,
                fit: BoxFit.cover,
                cacheWidth: cacheWidth,
                frameBuilder: _fadeIn,
                errorBuilder: (_, _, _) => fallback,
              );
            }
            return fallback;
          },
        ),
      ),
    );
  }

  static Widget _fadeIn(
    BuildContext context,
    Widget child,
    int? frame,
    bool synchronous,
  ) => ColoredBox(
    color: paper,
    child: synchronous || reduceMotion(context)
        ? child
        : AnimatedOpacity(
            opacity: frame == null ? 0 : 1,
            duration: const Duration(milliseconds: 260),
            child: child,
          ),
  );
}

/// The pinned cart button: how many dishes, and what they cost.
class CartBar extends StatelessWidget {
  const CartBar({required this.basket, required this.onTap, super.key});
  final Basket basket;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onTap,
    child: Row(
      children: [
        TweenAnimationBuilder<double>(
          // Pops whenever the number of dishes changes.
          key: ValueKey(basket.quantity),
          tween: Tween(begin: reduceMotion(context) ? 1 : .6, end: 1),
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutBack,
          builder: (context, value, child) =>
              Transform.scale(scale: value, child: child),
          child: Tag('${basket.quantity}'),
        ),
        const SizedBox(width: 12),
        const Expanded(child: Text('View cart')),
        Text(money(basket.subtotal)),
      ],
    ),
  );
}
