import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:pristine_andaman_driver/map_utils.dart' show apiKey;

/// One address suggestion shown under the search field.
class PlaceSuggestion {
  final String placeId;
  final String title;
  final String subtitle;

  const PlaceSuggestion(
      {required this.placeId, required this.title, this.subtitle = ''});

  String get fullText => subtitle.isEmpty ? title : '$title, $subtitle';
}

/// The parts of a selected address. A part Google does not return is empty.
class PlaceAddress {
  final String fullAddress;
  final String state;
  final String city;
  final String pincode;
  final String district;

  const PlaceAddress(
      {this.fullAddress = '',
      this.state = '',
      this.city = '',
      this.pincode = '',
      this.district = ''});
}

/// Address search with Google Places API (New), limited to India.
///
/// Uses the Maps key the app already has. A build can use another key with
/// --dart-define=PLACES_API_KEY=... The key is sent as a header, so it is not
/// part of any URL that could end up in an error message.
class PlacesService {
  PlacesService({http.Client? client}) : _client = client ?? http.Client();

  static const String _buildKey = String.fromEnvironment('PLACES_API_KEY');
  static const String _host = 'places.googleapis.com';
  static const Duration _timeout = Duration(seconds: 10);

  final http.Client _client;

  /// Google bills the typing and the final selection as one search when both
  /// carry the same token. Use a new token after each selection.
  static String newSessionToken() {
    final random = Random.secure();
    return List.generate(32, (_) => random.nextInt(16).toRadixString(16))
        .join();
  }

  Future<List<PlaceSuggestion>> search(
      String input, String sessionToken) async {
    final response = await _client
        .post(
          Uri.https(_host, '/v1/places:autocomplete'),
          headers: _headers('suggestions.placePrediction.placeId,'
              'suggestions.placePrediction.text,'
              'suggestions.placePrediction.structuredFormat'),
          body: json.encode({
            'input': input,
            'includedRegionCodes': ['in'],
            'languageCode': 'en',
            'sessionToken': sessionToken,
          }),
        )
        .timeout(_timeout);
    return parseSuggestions(_decode(response));
  }

  Future<PlaceAddress> details(String placeId, String sessionToken) async {
    final response = await _client
        .get(
          Uri.https(_host, '/v1/places/$placeId',
              {'languageCode': 'en', 'sessionToken': sessionToken}),
          headers: _headers('formattedAddress,addressComponents'),
        )
        .timeout(_timeout);
    return parseAddress(_decode(response));
  }

  void close() => _client.close();

  Map<String, String> _headers(String fieldMask) => {
        'Content-Type': 'application/json',
        'X-Goog-Api-Key': _buildKey.isNotEmpty ? _buildKey : apiKey,
        'X-Goog-FieldMask': fieldMask,
      };

  Map<String, dynamic> _decode(http.Response response) {
    if (response.statusCode != 200) {
      throw Exception('Address search failed (${response.statusCode})');
    }
    return json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }

  static List<PlaceSuggestion> parseSuggestions(Map<String, dynamic> data) {
    final result = <PlaceSuggestion>[];
    for (final item in (data['suggestions'] as List? ?? const [])) {
      final prediction = item['placePrediction'];
      if (prediction == null || prediction['placeId'] == null) continue;
      final format = prediction['structuredFormat'];
      final title = format?['mainText']?['text'] ?? prediction['text']?['text'];
      if (title == null) continue;
      result.add(PlaceSuggestion(
        placeId: prediction['placeId'].toString(),
        title: title.toString(),
        subtitle: format?['secondaryText']?['text']?.toString() ?? '',
      ));
    }
    return result;
  }

  static PlaceAddress parseAddress(Map<String, dynamic> data) {
    final components = data['addressComponents'] as List? ?? const [];

    // Google lists the parts from small to large. With two localities, such as
    // Bidhannagar and Kolkata, the last one is the city.
    String find(String type) {
      String value = '';
      for (final part in components) {
        final types = part['types'] as List? ?? const [];
        if (types.contains(type)) value = part['longText']?.toString() ?? '';
      }
      return value.trim();
    }

    String firstOf(List<String> types) =>
        types.map(find).firstWhere((v) => v.isNotEmpty, orElse: () => '');

    return PlaceAddress(
      fullAddress: data['formattedAddress']?.toString().trim() ?? '',
      state: find('administrative_area_level_1'),
      city: firstOf(['locality', 'postal_town', 'administrative_area_level_3']),
      pincode: find('postal_code').replaceAll(' ', ''),
      // In India level 3 is the district; level 2 is a division of several
      // districts, so it is not used.
      district: find('administrative_area_level_3'),
    );
  }
}
