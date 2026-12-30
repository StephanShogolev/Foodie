import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

class DeliveryAddress {
  const DeliveryAddress({
    required this.country,
    required this.city,
    required this.street,
    this.district = '',
    this.house = '',
    this.flat = '',
    this.point,
  });

  final String country, city, street, district, house, flat;
  final LatLng? point;

  String get streetAndHouse =>
      [street, house].where((value) => value.isNotEmpty).join(' ');
  String get label => [
    streetAndHouse,
    if (flat.isNotEmpty) 'Flat $flat',
    district,
    city,
    country,
  ].where((part) => part.isNotEmpty).join(', ');

  Future<DeliveryAddress?> verify() async {
    final query = [
      streetAndHouse,
      if (district.isNotEmpty) district,
      city,
      country,
    ].join(', ');
    final geocoder = Geocoding();
    final matches = await geocoder
        .locationFromAddress(query)
        .timeout(const Duration(seconds: 12));
    for (final match in matches.take(3)) {
      final places = await geocoder
          .placemarkFromCoordinates(match.latitude, match.longitude)
          .timeout(const Duration(seconds: 8));
      if (places.any(matchesPlacemark)) {
        return DeliveryAddress(
          country: country,
          city: city,
          street: street,
          district: district,
          house: house,
          flat: flat,
          point: LatLng(match.latitude, match.longitude),
        );
      }
    }
    return null;
  }

  bool matchesPlacemark(Placemark place) {
    String normalize(String? value) =>
        (value ?? '').trim().toLowerCase().replaceAll(RegExp(r'[.,\s-]+'), '');
    bool matches(String input, Iterable<String?> values) =>
        values.any((value) => normalize(value) == normalize(input));
    return matches(country, [place.country, place.isoCountryCode]) &&
        matches(city, [place.locality, place.subAdministrativeArea]) &&
        (matches(street, [place.thoroughfare]) ||
            (house.isEmpty &&
                matches(street, [
                  '${place.thoroughfare ?? ''} ${place.subThoroughfare ?? ''}',
                  '${place.subThoroughfare ?? ''} ${place.thoroughfare ?? ''}',
                ]))) &&
        (district.isEmpty ||
            matches(district, [
              place.subLocality,
              place.subAdministrativeArea,
            ])) &&
        (house.isEmpty || matches(house, [place.subThoroughfare]));
  }
}

class DeliveryLocation extends ChangeNotifier {
  DeliveryAddress? detected;
  DeliveryAddress? selected;
  bool _requested = false;
  bool _disposed = false;
  bool get available => selected != null || detected != null;
  LatLng? get point => selected?.point ?? detected?.point;

  void select(DeliveryAddress value) {
    selected = value;
    notifyListeners();
  }

  void clearSelection() {
    if (selected == null) return;
    selected = null;
    notifyListeners();
  }

  Future<void> detect({bool retry = false}) async {
    if ((_requested && !retry) ||
        kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.iOS &&
            defaultTargetPlatform != TargetPlatform.android)) {
      return;
    }
    _requested = true;
    if (!await Geolocator.isLocationServiceEnabled()) return;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.always &&
        permission != LocationPermission.whileInUse) {
      return;
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 10),
      ),
    );
    // Reduce precision before reverse geocoding and discard house-level data.
    double approximate(double value) => (value * 1000).round() / 1000;
    final point = LatLng(
      approximate(position.latitude),
      approximate(position.longitude),
    );
    final places = await Geocoding()
        .placemarkFromCoordinates(point.latitude, point.longitude)
        .timeout(const Duration(seconds: 8));
    final place = places
        .where((item) => item.thoroughfare?.trim().isNotEmpty == true)
        .firstOrNull;
    if (_disposed || place == null) return;
    detected = DeliveryAddress(
      country: place.country ?? '',
      city: place.locality ?? '',
      street: place.thoroughfare!,
      point: point,
    );
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class DeliveryLocationScope extends InheritedNotifier<DeliveryLocation> {
  const DeliveryLocationScope({
    required DeliveryLocation location,
    required super.child,
    super.key,
  }) : super(notifier: location);

  static DeliveryLocation? of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<DeliveryLocationScope>()
      ?.notifier;
}
