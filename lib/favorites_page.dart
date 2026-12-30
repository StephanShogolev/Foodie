import 'package:foodie_core/foodie_core.dart';
import 'package:material_ui/material_ui.dart';

import 'basket.dart';
import 'catalog_widgets.dart';
import 'food_widgets.dart';
import 'menu_page.dart';

class FavoritesPage extends StatefulWidget {
  const FavoritesPage({
    required this.api,
    required this.basket,
    this.hasAddress = false,
    super.key,
  });
  final FoodieApi api;
  final Basket basket;
  final bool hasAddress;

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  late Future<List<Venue>> favorites = load();
  final saving = <String>{};

  Future<List<Venue>> load() async {
    final ids = await widget.api.favoriteIds();
    if (ids.isEmpty) return [];
    final venues = await widget.api.restaurants();
    return venues.where((venue) => ids.contains(venue.id)).toList();
  }

  void reload() => setState(() {
    favorites = load();
  });

  Future<void> remove(Venue venue) async {
    if (saving.contains(venue.id)) return;
    setState(() => saving.add(venue.id));
    try {
      await widget.api.setFavorite(venue.id, false);
      if (mounted) reload();
    } catch (_) {
      if (mounted) alert(context, 'Couldn’t remove this favorite.');
    } finally {
      if (mounted) setState(() => saving.remove(venue.id));
    }
  }

  @override
  Widget build(BuildContext context) => AppFrame(
    tone: Tone.blush,
    children: [
      const PageTitle('Favorites'),
      FutureBuilder<List<Venue>>(
        future: favorites,
        builder: (context, snapshot) {
          if (snapshot.hasError) return failure(reload);
          final venues = snapshot.data;
          if (venues == null) return const SkeletonList();
          if (venues.isEmpty) {
            return const EmptyState(
              seed: 'favourites',
              message: 'Save a restaurant to find it here.',
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              for (final venue in venues)
                VenueCard(
                  venue: venue,
                  trailing: RoundAction(
                    icon: FoodIcons.heartFilled,
                    color: tomato,
                    background: venue.image == null ? paper : card,
                    label: 'Remove ${venue.name} from favorites',
                    onTap: saving.contains(venue.id)
                        ? null
                        : () => remove(venue),
                  ),
                  onTap: () async {
                    await open(
                      context,
                      MenuPage(
                        api: widget.api,
                        basket: widget.basket,
                        venue: venue,
                        hasAddress: widget.hasAddress,
                      ),
                    );
                    if (mounted) reload();
                  },
                ),
            ],
          );
        },
      ),
    ],
  );
}
