import 'package:flutter_test/flutter_test.dart';
import 'package:foodie/delivery_location.dart';
import 'package:foodie/delivery_time_filter.dart';
import 'package:geocoding/geocoding.dart';

void main() {
  test(
    'delivery time ranges include the selected bounds and 1 hr + shows all',
    () {
      const range = DeliveryTimeFilter.thirtyToForty;
      expect([29, 30, 35, 40, 41].where(range.includes), [30, 35, 40]);
      expect([5, 35, 55, 80].every(DeliveryTimeFilter.all.includes), isTrue);
    },
  );

  test(
    'address verification checks city, street and any entered house number',
    () {
      const address = DeliveryAddress(
        country: 'US',
        city: 'San Francisco',
        street: 'Market Street',
        house: '123',
        flat: '2',
      );
      const match = Placemark(
        isoCountryCode: 'US',
        locality: 'San Francisco',
        thoroughfare: 'Market Street',
        subThoroughfare: '123',
      );
      const wrongHouse = Placemark(
        isoCountryCode: 'US',
        locality: 'San Francisco',
        thoroughfare: 'Market Street',
        subThoroughfare: '124',
      );
      const wrongCity = Placemark(
        isoCountryCode: 'US',
        locality: 'Oakland',
        thoroughfare: 'Market Street',
        subThoroughfare: '123',
      );
      expect(address.matchesPlacemark(match), isTrue);
      expect(address.matchesPlacemark(wrongHouse), isFalse);
      expect(address.matchesPlacemark(wrongCity), isFalse);
      expect(address.label, 'Market Street 123, Flat 2, San Francisco, US');
    },
  );
}
