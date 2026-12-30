import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:foodie_core/foodie_core.dart';

import 'basket.dart';
import 'food_widgets.dart';
import 'catalog_widgets.dart';
import 'menu_page.dart';
import 'search_page.dart';
import 'delivery_location.dart';
import 'delivery_address_page.dart';
import 'delivery_time_filter.dart';

class CatalogPage extends StatefulWidget {
  const CatalogPage({
    required this.api,
    required this.basket,
    this.visits = 0,
    this.onSearch,
    super.key,
  });
  final FoodieApi api;
  final Basket basket;

  /// Changes when the tab is opened again.
  final int visits;

  /// Goes to the search tab. Without tabs, search opens as a page.
  final VoidCallback? onSearch;
  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  late Future<List<Venue>> venues;
  Set<String> favorites = {};
  String? address;
  DeliveryTimeFilter filter = DeliveryTimeFilter.all;
  bool showFilters = false;
  String? cuisine;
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
  void didUpdateWidget(CatalogPage old) {
    super.didUpdateWidget(old);
    if (old.visits != widget.visits) loadAccount();
  }

  @override
  void dispose() {
    unawaited(auth.cancel());
    super.dispose();
  }

  void reload() => setState(() {
    venues = widget.api.restaurants();
  });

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

  void search() {
    if (widget.onSearch case final onSearch?) {
      onSearch();
    } else {
      open(context, SearchPage(api: widget.api, basket: widget.basket));
    }
  }

  @override
  Widget build(BuildContext context) {
    final location = DeliveryLocationScope.of(context);
    final current = location?.selected?.label ?? address;
    final shown = current?.trim().isNotEmpty == true
        ? current!
        : location?.detected?.street;
    return AppFrame(
      onRefresh: () async {
        reload();
        await Future.wait([
          loadAccount(),
          venues.then<void>((_) {}, onError: (Object _) {}),
        ]);
      },
      below: _AddressBar(
        address: shown,
        onTap: () => editAddress(current ?? ''),
      ),
      compactBelow: shown,
      children: [
        Panel(
          onTap: search,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: const Row(
            spacing: 12,
            children: [
              FoodIcon(FoodIcons.search),
              Expanded(
                child: Text(
                  'Search restaurants',
                  style: TextStyle(color: muted),
                ),
              ),
            ],
          ),
        ),
        FutureBuilder<List<Venue>>(
          future: venues,
          builder: (context, state) {
            if (state.hasError) return failure(reload);
            if (!state.hasData) return const SkeletonList(count: 4);
            final all = state.data!;
            final cuisines = {
              for (final item in all)
                if (item.cuisine.isNotEmpty) item.cuisine,
            };
            final visible = all
                .where(
                  (item) =>
                      filter.includes(item.minutes) &&
                      (cuisine == null || item.cuisine == cuisine),
                )
                .toList();
            final saved = visible
                .where((item) => favorites.contains(item.id))
                .toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                if (cuisines.length > 1)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    child: Row(
                      spacing: 10,
                      children: [
                        for (final item in cuisines)
                          ToneTile(
                            label: item,
                            tone: Tone.of(item),
                            selected: item == cuisine,
                            onTap: () => setState(
                              () => cuisine = item == cuisine ? null : item,
                            ),
                          ),
                      ],
                    ),
                  ),
                if (saved.isNotEmpty) ...[
                  const SectionTitle('Favorites'),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        for (final item in saved)
                          _FavoriteTile(
                            venue: item,
                            onTap: () => venue(item),
                          ),
                      ],
                    ),
                  ),
                ],
                Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: SectionTitle(
                            filter != DeliveryTimeFilter.all
                                ? filter.label
                                : cuisine ?? 'All restaurants',
                          ),
                        ),
                        RoundAction(
                          icon: showFilters
                              ? FoodIcons.close
                              : FoodIcons.filter,
                          label: showFilters
                              ? 'Hide delivery time filter'
                              : 'Filter by delivery time',
                          color: showFilters ? card : brand,
                          background: showFilters ? brand : card,
                          onTap: () =>
                              setState(() => showFilters = !showFilters),
                        ),
                      ],
                    ),
                    AnimatedSize(
                      duration: Duration(
                        milliseconds: reduceMotion(context) ? 1 : 240,
                      ),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: showFilters
                          ? Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: DeliveryTimePanel(
                                selection: filter,
                                onSelected: (value) =>
                                    setState(() => filter = value),
                              ),
                            )
                          : const SizedBox(width: double.infinity),
                    ),
                  ],
                ),
                if (visible.isEmpty)
                  const EmptyState(
                    seed: 'filter',
                    message: 'No restaurants match this filter.',
                  ),
                for (final item in visible)
                  VenueCard(venue: item, onTap: () => venue(item)),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _AddressBar extends StatelessWidget {
  const _AddressBar({required this.address, required this.onTap});
  final String? address;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    radius: 18,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        spacing: 12,
        children: [
          const FoodIcon(FoodIcons.pin),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Delivery address',
                  style: TextStyle(color: muted, fontSize: 13, height: 1.2),
                ),
                Text(
                  address ?? 'Add your address',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
          const FoodIcon(FoodIcons.chevronDown, size: 20),
        ],
      ),
    ),
  );
}

class _FavoriteTile extends StatelessWidget {
  const _FavoriteTile({required this.venue, required this.onTap});
  final Venue venue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 164,
    child: Panel(
      onTap: onTap,
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FoodPhoto(
            source: venue.image,
            seed: venue.id,
            tone: venueTone(venue),
            height: 96,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  venue.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  '${venue.minutes} min',
                  style: const TextStyle(color: muted, fontSize: 14),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
