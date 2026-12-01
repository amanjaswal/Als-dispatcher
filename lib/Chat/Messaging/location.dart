import 'json_utils.dart';

class Location {
  final String? addressLine1;
  final String? state;
  final String? city;
  final String? zip;
  final String? country;
  final String? latitude;
  final String? longitude;

  const Location({
    this.addressLine1,
    this.state,
    this.city,
    this.zip,
    this.country,
    this.latitude,
    this.longitude,
  });

  factory Location.fromJson(Map<String, dynamic> json) => Location(
    addressLine1: readKey(json, 'addressLine1') as String?,
    state: readKey(json, 'state') as String?,
    city: readKey(json, 'city') as String?,
    zip: readKey(json, 'zip') as String?,
    country: readKey(json, 'country') as String?,
    latitude: readKey(json, 'latitude') as String?,
    longitude: readKey(json, 'longitude') as String?,
  );

  Map<String, dynamic> toJson() => {
    if (addressLine1 != null) 'addressLine1': addressLine1,
    if (state != null) 'state': state,
    if (city != null) 'city': city,
    if (zip != null) 'zip': zip,
    if (country != null) 'country': country,
    if (latitude != null) 'latitude': latitude,
    if (longitude != null) 'longitude': longitude,
  };
}
