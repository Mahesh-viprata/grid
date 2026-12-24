import 'package:dio/dio.dart';
import 'package:geolocator/geolocator.dart';
import '../constants/indian_states.dart';

class LocationData {
  final String address;
  final String location;
  final String city;
  final String state;
  final String pincode;
  final double? latitude;
  final double? longitude;
  final String? errorMessage;

  const LocationData({
    this.address = '',
    this.location = '',
    this.city = '',
    this.state = '',
    this.pincode = '',
    this.latitude,
    this.longitude,
    this.errorMessage,
  });

  bool get isSuccess => errorMessage == null;

  LocationData copyWith({
    String? address,
    String? location,
    String? city,
    String? state,
    String? pincode,
    double? latitude,
    double? longitude,
    String? errorMessage,
  }) {
    return LocationData(
      address: address ?? this.address,
      location: location ?? this.location,
      city: city ?? this.city,
      state: state ?? this.state,
      pincode: pincode ?? this.pincode,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

class LocationService {
  final Dio? dio;

  LocationService({this.dio});

  /// Requests location permissions, retrieves device coordinates, and reverse-geocodes
  /// them to populate hostel address fields.
  Future<LocationData> fetchCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationData(
          errorMessage: 'Location services are disabled. Please turn on GPS in device settings.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return const LocationData(
            errorMessage: 'Location permission was denied. You can enter the hostel address manually.',
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return const LocationData(
          errorMessage: 'Location permissions are permanently denied. Please enable them in app settings or enter address manually.',
        );
      }

      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 8),
          ),
        );
      } catch (_) {
        position = await Geolocator.getLastKnownPosition();
      }

      position ??= await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 6),
        ),
      );

      return await reverseGeocode(position.latitude, position.longitude);
    } catch (e) {
      return LocationData(
        errorMessage: 'Unable to get location: $e',
      );
    }
  }

  /// Reverse-geocodes latitude and longitude into address components using OpenStreetMap Nominatim.
  Future<LocationData> reverseGeocode(double lat, double lon) async {
    try {
      final client = dio ?? Dio();
      final response = await client.get(
        'https://nominatim.openstreetmap.org/reverse',
        queryParameters: {
          'format': 'json',
          'lat': lat,
          'lon': lon,
          'zoom': 18,
          'addressdetails': 1,
        },
        options: Options(
          headers: {
            'User-Agent': 'HostelGrid-App/1.0 (support@hostelgrid.in)',
            'Accept-Language': 'en',
          },
          sendTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 6),
        ),
      );

      if (response.statusCode == 200 && response.data is Map<String, dynamic>) {
        final data = response.data as Map<String, dynamic>;
        final addr = (data['address'] as Map<String, dynamic>?) ?? {};

        final houseNumber = (addr['house_number'] as String?)?.trim() ?? '';
        final building = (addr['building'] as String?)?.trim() ?? '';
        final road = (addr['road'] as String?)?.trim() ?? '';
        final suburb = (addr['suburb'] as String?)?.trim() ?? '';
        final neighbourhood = (addr['neighbourhood'] as String?)?.trim() ?? '';
        final residential = (addr['residential'] as String?)?.trim() ?? '';
        final city = (addr['city'] as String?) ??
            (addr['town'] as String?) ??
            (addr['village'] as String?) ??
            (addr['county'] as String?) ??
            '';
        final rawState = (addr['state'] as String?)?.trim() ?? '';
        final postcode = (addr['postcode'] as String?)?.trim() ?? '';

        final addressParts = <String>[];
        if (houseNumber.isNotEmpty) addressParts.add(houseNumber);
        if (building.isNotEmpty && building != houseNumber) addressParts.add(building);
        if (road.isNotEmpty) addressParts.add(road);
        final streetAddress = addressParts.isNotEmpty
            ? addressParts.join(', ')
            : (data['display_name'] as String? ?? '').split(',').take(2).join(', ').trim();

        String location = suburb.isNotEmpty
            ? suburb
            : (neighbourhood.isNotEmpty ? neighbourhood : residential);

        String matchedState = rawState;
        for (final s in kIndianStates) {
          if (s.toLowerCase() == rawState.toLowerCase()) {
            matchedState = s;
            break;
          }
        }

        String pincode = '';
        final pinMatch = RegExp(r'\b\d{6}\b').firstMatch(postcode);
        if (pinMatch != null) {
          pincode = pinMatch.group(0)!;
        } else if (postcode.isNotEmpty) {
          pincode = postcode.replaceAll(RegExp(r'\D'), '');
          if (pincode.length > 6) pincode = pincode.substring(0, 6);
        }

        return LocationData(
          address: streetAddress,
          location: location,
          city: city,
          state: matchedState,
          pincode: pincode,
          latitude: lat,
          longitude: lon,
        );
      }
    } catch (_) {}

    return LocationData(
      latitude: lat,
      longitude: lon,
      errorMessage: 'Coordinates acquired ($lat, $lon). Please fill the remaining address details manually.',
    );
  }
}
