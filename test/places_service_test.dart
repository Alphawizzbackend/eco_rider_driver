import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pristine_andaman_driver/Auth/Registration/signup_draft.dart';
import 'package:pristine_andaman_driver/utils/places_service.dart';

Map<String, dynamic> part(String name, [String? type]) => {
      'longText': name,
      if (type != null) 'types': [type, 'political'],
    };

void main() {
  group('address parts', () {
    test('district fills region, not the division', () {
      final a = PlacesService.parseAddress({
        'formattedAddress': 'Vijay Nagar, Indore, Madhya Pradesh 452001, India',
        'addressComponents': [
          part('Vijay Nagar', 'sublocality_level_1'),
          part('Indore', 'locality'),
          part('Malharganj', 'administrative_area_level_4'),
          part('Indore', 'administrative_area_level_3'),
          part('Indore Division', 'administrative_area_level_2'),
          part('Madhya Pradesh', 'administrative_area_level_1'),
          part('India', 'country'),
          part('452001', 'postal_code'),
        ],
      });
      expect(
          a.fullAddress, 'Vijay Nagar, Indore, Madhya Pradesh 452001, India');
      expect(a.state, 'Madhya Pradesh');
      expect(a.city, 'Indore');
      expect(a.pincode, '452001');
      expect(a.district, 'Indore');
    });

    test('uses the larger of two localities as the city', () {
      final a = PlacesService.parseAddress({
        'addressComponents': [
          part('Bidhannagar', 'locality'),
          part('Kolkata', 'locality'),
          part('North 24 Parganas', 'administrative_area_level_3'),
        ],
      });
      expect(a.city, 'Kolkata');
      expect(a.district, 'North 24 Parganas');
    });

    test('missing parts are empty, also without types', () {
      final a = PlacesService.parseAddress({
        'formattedAddress': 'Calangute Beach, Goa, India',
        'addressComponents': [
          part('Calangute Beach'),
          part('Goa', 'administrative_area_level_1'),
        ],
      });
      expect(a.state, 'Goa');
      expect([a.city, a.pincode, a.district], ['', '', '']);
      expect(PlacesService.parseAddress({}).fullAddress, '');
    });
  });

  group('requests', () {
    test('search is limited to India and keeps the key out of the URL',
        () async {
      late http.Request sent;
      final service = PlacesService(client: MockClient((request) async {
        sent = request;
        return http.Response(
            json.encode({
              'suggestions': [
                {
                  'placePrediction': {
                    'placeId': 'abc',
                    'structuredFormat': {
                      'mainText': {'text': 'Vijay Nagar'},
                      'secondaryText': {'text': 'Indore'},
                    },
                  },
                },
                {'queryPrediction': {}},
              ],
            }),
            200);
      }));
      final result = await service.search('Vijay', 'token');
      expect(result.single.fullText, 'Vijay Nagar, Indore');
      expect(json.decode(sent.body)['includedRegionCodes'], ['in']);
      expect(sent.url.hasQuery, false);
      expect(sent.headers['X-Goog-Api-Key'], isNotEmpty);
    });

    test('a refused request is an error, no results are not', () async {
      final refused = PlacesService(
          client: MockClient((_) async => http.Response('{}', 403)));
      expect(refused.search('Vijay', 'token'), throwsException);
      final empty = PlacesService(
          client: MockClient((_) async => http.Response('{}', 200)));
      expect(await empty.search('zzzz', 'token'), isEmpty);
    });
  });

  group('auto-fill', () {
    test('replaces values, clears old results, keeps typed text', () {
      final draft = SignupDraft();
      draft.autoFill(draft.pincode, '452001');
      expect(draft.pincode.text, '452001');
      draft.autoFill(draft.pincode, '');
      expect(draft.pincode.text, '');

      draft.autoFill(draft.pincode, '452001');
      draft.pincode.text = '452010';
      draft.autoFill(draft.pincode, '');
      expect(draft.pincode.text, '452010');

      final TextEditingController city = draft.city..text = 'Typed';
      draft.autoFill(city, '');
      expect(city.text, 'Typed');
    });
  });

  test('licence number loses spaces and hyphens', () {
    expect(normalizeLicenceNumber(' mp09 2011-0012345 '), 'MP0920110012345');
    expect(normalizeLicenceNumber(' - '), '');
  });
}
