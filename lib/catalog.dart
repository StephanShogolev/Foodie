import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:foodie_core/foodie_core.dart';
import 'package:url_launcher/url_launcher.dart';

import 'account.dart';
import 'basket.dart';
import 'orders.dart';
import 'theme.dart';

const _basil = '7c819d92-ea01-4405-a404-c502de590aa1';
const _photos = <String, String>{
  '74247270-b515-493f-b0b7-dc9af21f1351': '376513742b453c1b.png',
  '74247270-b515-493f-b0b7-dc9af21f1352': 'f7999a914da15d16.png',
  '74247270-b515-493f-b0b7-dc9af21f1353': 'dcadc09158028a35.png',
};

class CatalogPage extends StatefulWidget {
  const CatalogPage({required this.api, required this.basket, super.key});
  final FoodieApi api;
  final Basket basket;
  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  late Future<List<Venue>> venues;
  Set<String> favorites = {};
  String? address;
  bool fastOnly = true;
  late final StreamSubscription<AuthState> auth;
  @override
  void initState() {
    super.initState();
    venues = widget.api.restaurants();
    auth = widget.api.authChanges.listen((_) => loadAccount());
    loadAccount();
  }

  Future<void> loadAccount() async {
    final account = widget.api.userId;
    try {
      final result = await widget.api.favoriteIds();
      final profile = await widget.api.profile();
      if (mounted && widget.api.userId == account) {
        setState(() {
          favorites = result;
          address = profile?['delivery_address'] as String?;
        });
      }
    } catch (_) {
      if (mounted && widget.api.userId == account && account == null) {
        setState(() {
          favorites = {};
          address = null;
        });
      }
    }
  }

  @override
  void dispose() {
    unawaited(auth.cancel());
    super.dispose();
  }

  void reload() => setState(() => venues = widget.api.restaurants());

  Future<void> venue(Venue v) async {
    await open(
      context,
      MenuPage(api: widget.api, basket: widget.basket, venue: v),
    );
    if (mounted) loadAccount();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.basket,
    builder: (context, _) => FoodFrame(
      showBack: false,
      footer: widget.basket.empty
          ? null
          : FilledButton(
              onPressed: () => open(
                context,
                CartPage(api: widget.api, basket: widget.basket),
              ),
              child: Text('View cart · ${widget.basket.quantity}'),
            ),
      children: [
        Row(
          children: [
            Glass(
              onTap: () async {
                await open(
                  context,
                  AccountPage(api: widget.api, basket: widget.basket),
                );
                if (mounted) loadAccount();
              },
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: const Text('Account'),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Glass(
                onTap: () async {
                  await open(
                    context,
                    AccountPage(api: widget.api, basket: widget.basket),
                  );
                  if (mounted) loadAccount();
                },
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Delivery address',
                      style: TextStyle(fontSize: 13),
                    ),
                    Text(
                      address?.trim().isNotEmpty == true
                          ? address!
                          : 'Add your address',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        Glass(
          onTap: () =>
              open(context, SearchPage(venues: venues, onVenue: venue)),
          child: const Center(
            child: Text(
              'Search restaurants',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        FutureBuilder<List<Venue>>(
          future: venues,
          builder: (context, state) {
            if (state.hasError) return failure(reload);
            if (!state.hasData) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final all = state.data!;
            final saved = all.where((item) => favorites.contains(item.id));
            final visible = all
                .where((item) => !fastOnly || item.minutes < 40)
                .toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (saved.isNotEmpty) ...[
                  section(context, 'Favorites'),
                  const SizedBox(height: 12),
                  for (final item in saved)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: VenueCard(venue: item, onTap: () => venue(item)),
                    ),
                ],
                Row(
                  children: [
                    Expanded(
                      child: section(
                        context,
                        fastOnly ? 'Under 40 min' : 'All restaurants',
                      ),
                    ),
                    RoundAction(
                      icon: const DesignIcon('4488e158d0628681.svg'),
                      label: fastOnly
                          ? 'Show all restaurants'
                          : 'Filter under 40 minutes',
                      onTap: () => setState(() => fastOnly = !fastOnly),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (visible.isEmpty)
                  const Glass(child: Text('No restaurants match this filter.')),
                for (final item in visible)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: VenueCard(
                      venue: item,
                      photo: item.id == _basil,
                      onTap: () => venue(item),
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

class VenueCard extends StatelessWidget {
  const VenueCard({
    required this.venue,
    required this.onTap,
    this.photo = false,
    super.key,
  });
  final Venue venue;
  final VoidCallback onTap;
  final bool photo;
  @override
  Widget build(BuildContext context) => Glass(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (photo) ...[
          const FoodPhoto(asset: '376513742b453c1b.png', height: 125),
          const SizedBox(height: 7),
        ],
        section(context, venue.name),
        const SizedBox(height: 4),
        note(
          '${venue.cuisine.isEmpty ? 'Restaurant' : venue.cuisine} · ${venue.minutes} min',
        ),
      ],
    ),
  );
}

class FoodPhoto extends StatelessWidget {
  const FoodPhoto({this.asset, this.remote, required this.height, super.key});
  final String? asset, remote;
  final double height;
  @override
  Widget build(BuildContext context) {
    final fallback = asset == null
        ? ColoredBox(
            color: lime,
            child: const Center(
              child: Icon(Icons.restaurant_menu, color: brand),
            ),
          )
        : Image.asset('assets/design/$asset', fit: BoxFit.cover);
    final uri = Uri.tryParse(remote ?? '');
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: uri?.scheme == 'https' && uri!.host.isNotEmpty
            ? Image.network(
                uri.toString(),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              )
            : fallback,
      ),
    );
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage({required this.venues, required this.onVenue, super.key});
  final Future<List<Venue>> venues;
  final Future<void> Function(Venue) onVenue;
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  String query = '';
  @override
  Widget build(BuildContext context) => FoodFrame(
    children: [
      title(context, 'Search'),
      Glass(
        child: TextField(
          autofocus: true,
          onChanged: (value) =>
              setState(() => query = value.toLowerCase().trim()),
          decoration: const InputDecoration(
            hintText: 'Search restaurants',
            prefixIcon: Padding(
              padding: EdgeInsets.all(10),
              child: DesignIcon('d502972ef5b50174.svg'),
            ),
            border: InputBorder.none,
          ),
        ),
      ),
      FutureBuilder<List<Venue>>(
        future: widget.venues,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Glass(
              child: Text('Search is temporarily unavailable.'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final found = snapshot.data!
              .where(
                (v) => '${v.name} ${v.cuisine}'.toLowerCase().contains(query),
              )
              .toList();
          if (found.isEmpty) {
            return const Glass(child: Text('No matching restaurants.'));
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final v in found)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: VenueCard(
                    venue: v,
                    photo: v.id == _basil,
                    onTap: () => widget.onVenue(v),
                  ),
                ),
              Glass(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    section(context, 'Delivery area'),
                    for (final v in found)
                      TextButton.icon(
                        icon: const Icon(Icons.place_outlined),
                        label: Text(v.name),
                        onPressed: () => showMaps(context, v),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ],
  );
}

Future<void> showMaps(BuildContext context, Venue v) async {
  final place = v.lat != null && v.lng != null
      ? '${v.lat},${v.lng}'
      : '${v.name}, ${v.address}';
  final google = Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': place,
  });
  if (defaultTargetPlatform != TargetPlatform.iOS) {
    if (!await launchUrl(google, mode: LaunchMode.externalApplication) &&
        context.mounted) {
      alert(context, 'Maps is unavailable.');
    }
    return;
  }
  if (!context.mounted) return;
  final chosen = await showModalBottomSheet<Uri>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: const Text('Apple Maps'),
            onTap: () => Navigator.pop(
              context,
              Uri.https('maps.apple.com', '/', {'q': place}),
            ),
          ),
          ListTile(
            title: const Text('Google Maps'),
            onTap: () => Navigator.pop(context, google),
          ),
        ],
      ),
    ),
  );
  if (chosen != null &&
      !await launchUrl(chosen, mode: LaunchMode.externalApplication) &&
      context.mounted) {
    alert(context, 'Maps is unavailable.');
  }
}

class MenuPage extends StatefulWidget {
  const MenuPage({
    required this.api,
    required this.basket,
    required this.venue,
    super.key,
  });
  final FoodieApi api;
  final Basket basket;
  final Venue venue;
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
    if (widget.api.userId == null) {
      await open(context, AuthPage(api: widget.api));
      if (!mounted || widget.api.userId == null) return;
      await refreshFavorite();
    }
    if (!mounted) return;
    setState(() => favoriteBusy = true);
    try {
      await widget.api.setFavorite(widget.venue.id, !favorite);
      if (mounted) setState(() => favorite = !favorite);
    } catch (_) {
      if (mounted) alert(context, 'Couldn’t update favorites.');
    } finally {
      if (mounted) setState(() => favoriteBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.basket,
    builder: (context, _) => FoodFrame(
      actions: [
        RoundAction(
          icon: const DesignIcon('52cac979104d67f0.svg'),
          label: 'Search menu',
          onTap: () => setState(() {
            showSearch = !showSearch;
            query = '';
          }),
        ),
        RoundAction(
          icon: favorite
              ? const Icon(Icons.favorite)
              : const DesignIcon('aacf42d0f33bb09c.svg'),
          label: favorite ? 'Remove favorite' : 'Save favorite',
          onTap: toggle,
        ),
      ],
      footer: widget.basket.empty
          ? null
          : FilledButton(
              onPressed: () => open(
                context,
                CartPage(api: widget.api, basket: widget.basket),
              ),
              child: Text('View cart · ${widget.basket.quantity}'),
            ),
      children: [
        title(context, widget.venue.name),
        Row(
          children: [
            Expanded(
              child: note(
                '${widget.venue.cuisine} · ${widget.venue.minutes} min',
              ),
            ),
            TextButton(
              onPressed: () => showMaps(context, widget.venue),
              child: const Text('Map'),
            ),
          ],
        ),
        if (showSearch)
          Glass(
            child: TextField(
              autofocus: true,
              onChanged: (v) => setState(() => query = v.trim().toLowerCase()),
              decoration: const InputDecoration(hintText: 'Search dishes'),
            ),
          ),
        FutureBuilder<List<Dish>>(
          future: dishes,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return failure(
                () => setState(() => dishes = widget.api.menu(widget.venue.id)),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final data = snapshot.data!;
            final categories = {'Popular', ...data.map((d) => d.category)};
            final items = data
                .where(
                  (d) =>
                      (category == 'Popular' || d.category == category) &&
                      '${d.name} ${d.details}'.toLowerCase().contains(query),
                )
                .toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final c in categories)
                      ChoiceChip(
                        label: Text(c),
                        selected: c == category,
                        selectedColor: lime,
                        onSelected: (_) => setState(() => category = c),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (items.isEmpty)
                  const Glass(child: Text('No matching dishes.')),
                for (final dish in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Glass(
                      onTap: () => open(
                        context,
                        DishPage(
                          venue: widget.venue,
                          dish: dish,
                          basket: widget.basket,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_photos.containsKey(dish.id) ||
                              dish.image != null) ...[
                            FoodPhoto(
                              asset: _photos[dish.id],
                              remote: dish.image,
                              height: dish.id.endsWith('1351') ? 125 : 105,
                            ),
                            const SizedBox(height: 7),
                          ],
                          Text(
                            dish.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (dish.nutrition.isNotEmpty) note(dish.nutrition),
                          Text(
                            money(dish.price),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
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
      final replace = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Start a new cart?'),
          content: const Text(
            'A cart can contain dishes from one restaurant at a time.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep cart'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Replace cart'),
            ),
          ],
        ),
      );
      if (!mounted || replace != true) return;
    }
    try {
      basket.add(widget.venue, widget.dish, count, removed);
      if (mounted) Navigator.pop(context);
    } on StateError catch (e) {
      if (mounted) alert(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dish = widget.dish;
    return FoodFrame(
      footer: Row(
        children: [
          StepperButtons(
            value: count,
            min: 1,
            onChange: (v) => setState(() => count = v),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              onPressed: add,
              child: Text('Add to cart · ${money(count * dish.price)}'),
            ),
          ),
        ],
      ),
      children: [
        title(context, dish.name),
        note(
          [
            dish.nutrition,
            money(dish.price),
          ].where((s) => s.isNotEmpty).join(' · '),
        ),
        FoodPhoto(asset: _photos[dish.id], remote: dish.image, height: 197),
        if (dish.details.isNotEmpty) Glass(child: Text(dish.details)),
        if (dish.ingredients.isNotEmpty)
          Glass(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                section(context, 'Remove ingredients'),
                for (final ingredient in dish.ingredients)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(ingredient),
                    value: removed.contains(ingredient),
                    onChanged: (yes) => setState(() {
                      if (yes == true) {
                        removed.add(ingredient);
                      } else {
                        removed.remove(ingredient);
                      }
                    }),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class StepperButtons extends StatelessWidget {
  const StepperButtons({
    required this.value,
    required this.onChange,
    this.min = 0,
    super.key,
  });
  final int value, min;
  final ValueChanged<int> onChange;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        onPressed: value > min ? () => onChange(value - 1) : null,
        tooltip: 'Decrease',
        icon: const Icon(Icons.remove),
        visualDensity: VisualDensity.compact,
      ),
      Text('$value', style: const TextStyle(fontWeight: FontWeight.w700)),
      IconButton(
        onPressed: value < 20 ? () => onChange(value + 1) : null,
        tooltip: 'Increase',
        icon: const Icon(Icons.add),
        visualDensity: VisualDensity.compact,
      ),
    ],
  );
}
