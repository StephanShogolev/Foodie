import 'package:flutter_map/flutter_map.dart';
import 'package:foodie_core/foodie_core.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'basket.dart';
import 'catalog_widgets.dart';
import 'delivery_location.dart';
import 'food_map.dart';
import 'food_widgets.dart';
import 'menu_page.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({
    required this.api,
    required this.basket,
    this.visits = 0,
    super.key,
  });
  final FoodieApi api;
  final Basket basket;

  /// Changes when the tab is opened again.
  final int visits;
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late Future<List<Venue>> loading = widget.api.restaurants();
  String query = '';
  String? selectedId;
  bool hasAddress = false;

  @override
  void initState() {
    super.initState();
    loadAddress();
  }

  @override
  void didUpdateWidget(SearchPage old) {
    super.didUpdateWidget(old);
    if (old.visits != widget.visits) loadAddress();
  }

  Future<void> loadAddress() async {
    try {
      final profile = await widget.api.profile();
      if (mounted) {
        setState(() => hasAddress = profile?.address.isNotEmpty == true);
      }
    } catch (_) {
      // Without an address the menu only leaves out the estimate.
    }
  }

  void show(Venue venue) => open(
    context,
    MenuPage(
      api: widget.api,
      basket: widget.basket,
      venue: venue,
      hasAddress: hasAddress,
    ),
  );

  LatLng? point(Venue venue) => venue.lat != null && venue.lng != null
      ? LatLng(venue.lat!, venue.lng!)
      : null;

  @override
  Widget build(BuildContext context) {
    final where = DeliveryLocationScope.of(context)?.point;
    return AppFrame(
      tone: Tone.sky,
      children: [
        const PageTitle('Search'),
        TextField(
          onChanged: (value) => setState(() {
            query = value.toLowerCase().trim();
            selectedId = null;
          }),
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Restaurant or cuisine',
            contentPadding: EdgeInsets.symmetric(vertical: 18),
            prefixIcon: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Padding(
                padding: EdgeInsets.only(left: 16, right: 10),
                child: FoodIcon(FoodIcons.search),
              ),
            ),
          ),
        ),
        FutureBuilder<List<Venue>>(
          future: loading,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return failure(
                () => setState(() {
                  loading = widget.api.restaurants();
                }),
              );
            }
            final venues = snapshot.data;
            if (venues == null) {
              return const SkeletonList(count: 1, height: 360);
            }
            final found = venues
                .where(
                  (venue) => '${venue.name} ${venue.cuisine}'
                      .toLowerCase()
                      .contains(query),
                )
                .toList();
            final selected =
                found.where((venue) => venue.id == selectedId).firstOrNull ??
                found.firstOrNull;
            final mapped = found.where((venue) => point(venue) != null);
            final center = selected == null ? null : point(selected);
            final height = (MediaQuery.sizeOf(context).height * .5).clamp(
              280.0,
              460.0,
            );
            final missingPins = found.where(
              (venue) => point(venue) == null && venue != selected,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                FoodMap(
                  height: height,
                  center: center ?? where ?? mapped.map(point).firstOrNull,
                  markers: [
                    if (where != null)
                      Marker(
                        point: where,
                        width: 16,
                        height: 16,
                        child: Semantics(
                          label: 'Your approximate location',
                          child: const DesignIcon('9a702cfcb9a1248f.svg'),
                        ),
                      ),
                    for (final venue in mapped)
                      Marker(
                        point: point(venue)!,
                        height: 48,
                        width: 145,
                        child: Center(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: venue == selected
                                  ? brand
                                  : card,
                              foregroundColor: venue == selected
                                  ? card
                                  : brand,
                              minimumSize: const Size(44, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              shape: const StadiumBorder(),
                              textStyle: const TextStyle(
                                fontFamily: foodieFont,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onPressed: () =>
                                setState(() => selectedId = venue.id),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                DesignIcon(
                                  venue == selected
                                      ? 'b2500d9287b30516.svg'
                                      : 'b0cca94a4e64d22e.svg',
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    venue.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                  overlay: selected == null
                      ? null
                      : VenueCard(
                          venue: selected,
                          compact: true,
                          onTap: () => show(selected),
                        ),
                ),
                if (found.isEmpty)
                  const EmptyState(
                    seed: 'search',
                    message: 'No matching restaurants.',
                  ),
                for (final venue in missingPins)
                  VenueCard(venue: venue, onTap: () => show(venue)),
              ],
            );
          },
        ),
      ],
    );
  }
}
