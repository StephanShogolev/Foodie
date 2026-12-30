import 'package:material_ui/material_ui.dart';
import 'package:foodie_core/foodie_core.dart';

import 'food_widgets.dart';

import 'account.dart';
import 'basket.dart';
import 'catalog_widgets.dart';
import 'dish_page.dart';
import 'orders.dart';
import 'delivery_location.dart';

class MenuPage extends StatefulWidget {
  const MenuPage({
    required this.api,
    required this.basket,
    required this.venue,
    this.hasAddress = false,
    super.key,
  });
  final FoodieApi api;
  final Basket basket;
  final Venue venue;
  final bool hasAddress;
  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  late Future<List<Dish>> dishes;
  String category = 'Popular', query = '';
  bool favorite = false, favoriteBusy = false, showSearch = false;
  @override
  void initState() {
    super.initState();
    dishes = widget.api.menu(widget.venue.id);
    refreshFavorite();
  }

  Future<void> refreshFavorite() async {
    try {
      final ids = await widget.api.favoriteIds();
      if (mounted) setState(() => favorite = ids.contains(widget.venue.id));
    } catch (_) {}
  }

  Future<void> toggle() async {
    if (favoriteBusy) return;
    final saved = !favorite;
    if (widget.api.userId == null) {
      await open(context, AuthPage(api: widget.api));
      if (!mounted || widget.api.userId == null) return;
    }
    setState(() => favoriteBusy = true);
    try {
      await widget.api.setFavorite(widget.venue.id, saved);
      Haptics.success();
      if (mounted) setState(() => favorite = saved);
    } catch (_) {
      if (mounted) alert(context, 'Couldn’t update favorites.');
    } finally {
      if (mounted) setState(() => favoriteBusy = false);
    }
  }

  void openDish(Dish dish) => open(
    context,
    DishPage(venue: widget.venue, dish: dish, basket: widget.basket),
  );

  @override
  Widget build(BuildContext context) {
    final venue = widget.venue;
    final deliverable =
        widget.hasAddress ||
        DeliveryLocationScope.of(context)?.available == true;
    return ListenableBuilder(
      listenable: widget.basket,
      builder: (context, _) => AppFrame(
        tone: venueTone(venue),
        actions: [
          RoundAction(
            icon: showSearch ? FoodIcons.close : FoodIcons.search,
            label: showSearch ? 'Close search' : 'Search menu',
            onTap: () => setState(() {
              showSearch = !showSearch;
              query = '';
            }),
          ),
          RoundAction(
            icon: favorite ? FoodIcons.heartFilled : FoodIcons.heart,
            color: favorite ? tomato : brand,
            label: favorite ? 'Remove favorite' : 'Save favorite',
            onTap: toggle,
          ),
        ],
        footer: widget.basket.empty
            ? null
            : CartBar(
                basket: widget.basket,
                onTap: () => open(
                  context,
                  CartPage(api: widget.api, basket: widget.basket),
                ),
              ),
        children: [
          PageTitle(
            venue.name,
            note: venue.cuisine.isEmpty ? null : venue.cuisine,
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (deliverable)
                Tag(
                  'About ${venue.minutes} min',
                  icon: FoodIcons.clock,
                  color: venueTone(venue).field,
                ),
              Tag(
                deliveryFee(venue.fee),
                icon: FoodIcons.bike,
                color: card,
              ),
            ],
          ),
          if (showSearch)
            TextField(
              autofocus: true,
              onChanged: (v) => setState(() => query = v.trim().toLowerCase()),
              decoration: const InputDecoration(
                hintText: 'Search dishes',
                prefixIcon: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Padding(
                    padding: EdgeInsets.only(left: 16, right: 10),
                    child: FoodIcon(FoodIcons.search),
                  ),
                ),
                contentPadding: EdgeInsets.symmetric(vertical: 18),
              ),
            ),
          FutureBuilder<List<Dish>>(
            future: dishes,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return failure(
                  () => setState(() {
                    dishes = widget.api.menu(venue.id);
                  }),
                );
              }
              if (!snapshot.hasData) return const SkeletonList();
              final data = snapshot.data!;
              final categories = {'Popular', ...data.map((d) => d.category)};
              final items = data
                  .where(
                    (d) =>
                        (category == 'Popular' || d.category == category) &&
                        '${d.name} ${d.details}'.toLowerCase().contains(query),
                  )
                  .toList();
              // The dish with a photo leads; the rest follow two by two.
              final lead = items.where((d) => d.image != null).firstOrNull;
              final rest = items.where((d) => d != lead).toList();
              final columns =
                  MediaQuery.textScalerOf(context).scale(16) > 21 ? 1 : 2;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  PillTabs<String>(
                    values: categories,
                    selected: category,
                    label: (value) => value,
                    onSelected: (value) => setState(() => category = value),
                  ),
                  if (items.isEmpty)
                    const EmptyState(
                      seed: 'dishes',
                      message: 'No matching dishes.',
                    ),
                  if (lead != null)
                    _DishCard(
                      dish: lead,
                      photoHeight: 190,
                      onTap: () => openDish(lead),
                    ),
                  for (var start = 0; start < rest.length; start += columns)
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 12,
                        children: [
                          for (var i = start; i < start + columns; i++)
                            Expanded(
                              child: i < rest.length
                                  ? _DishCard(
                                      dish: rest[i],
                                      photoHeight: 112,
                                      onTap: () => openDish(rest[i]),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DishCard extends StatelessWidget {
  const _DishCard({
    required this.dish,
    required this.photoHeight,
    required this.onTap,
  });
  final Dish dish;
  final double photoHeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: onTap,
    padding: const EdgeInsets.all(8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FoodPhoto(source: dish.image, seed: dish.id, height: photoHeight),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(dish.name, style: Theme.of(context).textTheme.titleMedium),
              if (dish.nutrition.isNotEmpty)
                Text(
                  dish.nutrition,
                  style: const TextStyle(color: muted, fontSize: 14),
                ),
              const SizedBox(height: 6),
              Text(
                money(dish.price),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
