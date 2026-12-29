import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:foodie_core/foodie_core.dart';

import 'account.dart';
import 'basket.dart';
import 'orders.dart';
import 'food_widgets.dart';
import 'catalog_widgets.dart';
import 'menu_page.dart';
import 'search_page.dart';
import 'delivery_location.dart';
import 'delivery_address_page.dart';
import 'delivery_time_filter.dart';
import 'theme.dart';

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
  DeliveryTimeFilter filter = DeliveryTimeFilter.all;
  bool showFilters = false;
  bool scheduledLocation = false;
  late final StreamSubscription<AuthState> auth;
  @override
  void initState() {
    super.initState();
    venues = widget.api.restaurants();
    auth = widget.api.authChanges.listen((_) => loadAccount());
    loadAccount();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final location = DeliveryLocationScope.of(context);
    if (location == null || scheduledLocation) return;
    scheduledLocation = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        await location.detect();
      } catch (_) {
        // The address form also supports manual entry.
      }
    });
  }

  Future<void> editAddress(String previous) async {
    final location = DeliveryLocationScope.of(context);
    final result = await open<DeliveryAddress>(
      context,
      DeliveryAddressPage(previous: previous),
    );
    if (result == null || !mounted) return;
    location?.select(result);
    if (widget.api.userId == null) return;
    try {
      final profile = await widget.api.profile();
      await widget.api.updateProfile(
        CustomerProfile(name: profile?.name ?? '', address: result.label),
      );
      if (mounted) loadAccount();
    } catch (_) {
      if (mounted) alert(context, 'Couldn’t save the address to your profile.');
    }
  }

  Future<void> loadAccount() async {
    final account = widget.api.userId;
    try {
      final result = await widget.api.favoriteIds();
      final profile = await widget.api.profile();
      if (mounted && widget.api.userId == account) {
        setState(() {
          favorites = result;
          address = profile?.address;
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
      MenuPage(
        api: widget.api,
        basket: widget.basket,
        venue: v,
        hasAddress: address?.isNotEmpty == true,
      ),
    );
    if (mounted) loadAccount();
  }

  @override
  Widget build(BuildContext context) {
    final location = DeliveryLocationScope.of(context);
    final current = location?.selected?.label ?? address;
    return ListenableBuilder(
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: const Text('Account'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Glass(
                  onTap: () => editAddress(current ?? ''),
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
                        current?.trim().isNotEmpty == true
                            ? current!
                            : location?.detected?.street ?? 'Add your address',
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
              final saved = all.where(
                (item) =>
                    favorites.contains(item.id) &&
                    filter.includes(item.minutes),
              );
              final visible = all
                  .where((item) => filter.includes(item.minutes))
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
                          filter == DeliveryTimeFilter.all
                              ? 'All restaurants'
                              : filter.label,
                        ),
                      ),
                      IconButton(
                        tooltip: showFilters
                            ? 'Hide delivery time filter'
                            : 'Filter by delivery time',
                        isSelected: showFilters,
                        style: IconButton.styleFrom(
                          backgroundColor: brand,
                          minimumSize: const Size.square(48),
                        ),
                        icon: const SizedBox.square(
                          dimension: 24,
                          child: DesignIcon('cd0a0869a8e1a24a.svg'),
                        ),
                        onPressed: () =>
                            setState(() => showFilters = !showFilters),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (showFilters) ...[
                    DeliveryTimePanel(
                      selection: filter,
                      onSelected: (value) => setState(() => filter = value),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (visible.isEmpty)
                    const Glass(
                      child: Text('No restaurants match this filter.'),
                    ),
                  for (final item in visible)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: VenueCard(venue: item, onTap: () => venue(item)),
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
