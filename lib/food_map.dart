import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'theme.dart';

class FoodMap extends StatelessWidget {
  const FoodMap({
    required this.height,
    this.center,
    this.markers = const [],
    this.overlay,
    super.key,
  });

  final double height;
  final LatLng? center;
  final List<Marker> markers;
  final Widget? overlay;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(28),
    child: SizedBox(
      height: height,
      child: Stack(
        children: [
          Positioned.fill(
            child: FlutterMap(
              key: ValueKey(center),
              options: MapOptions(
                initialCenter: center ?? const LatLng(20, 0),
                initialZoom: center == null ? 2 : 14,
                backgroundColor: const Color(0xffdee3cc),
                interactionOptions: const InteractionOptions(
                  flags:
                      InteractiveFlag.drag |
                      InteractiveFlag.pinchZoom |
                      InteractiveFlag.doubleTapZoom,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.stephanshogolev.foodie',
                  panBuffer: 0,
                ),
                MarkerLayer(markers: markers),
              ],
            ),
          ),
          if (overlay != null)
            Positioned(left: 12, right: 12, bottom: 38, child: overlay!),
          Positioned(
            right: 6,
            bottom: 3,
            child: Material(
              color: paper,
              borderRadius: BorderRadius.circular(4),
              child: InkWell(
                onTap: () =>
                    launchUrl(Uri.https('www.openstreetmap.org', '/copyright')),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  child: Text(
                    '© OpenStreetMap contributors',
                    style: TextStyle(fontSize: 11, color: brand),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
