import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:smart_daily_planner/features/locations/data/nearby.dart';
import 'package:smart_daily_planner/core/network/planner_client.dart';

void main() {
  const center = LatLng(2.321234, 111.842345);
  test('public lookup rounds coordinates and sorts unique nearby nodes and buildings', () async {
    final client = MockClient((req) async {
      expect(req.headers.containsKey('Authorization'), isFalse);
      expect(req.bodyFields['data'], contains('2.321,111.842'));
      expect(req.bodyFields['data'], isNot(contains('2.321234')));
      return http.Response(
        jsonEncode({
          'elements': [
            {
              'tags': {'name': 'Shop'},
              'center': {'lat': 2.325, 'lon': 111.842},
            },
            {
              'tags': {'name': 'Library'},
              'lat': 2.321,
              'lon': 111.842,
            },
            {
              'tags': {'name': 'Library'},
              'lat': 2.32101,
              'lon': 111.842,
            },
            {
              'tags': {'name': 'Far'},
              'lat': 2.35,
              'lon': 111.842,
            },
          ],
        }),
        200,
      );
    });
    final rows = await publicPlaces(client, center);
    expect(rows.map((e) => e.pin.name), ['Library', 'Shop']);
    expect(rows.first.pin.id, isNull);
  });
  test(
    'registered facilities use selected coordinates and preserve IDs',
    () async {
      final api = PlannerClient(
        Uri.parse('https://example.org/api/v1/'),
        MockClient((req) async {
          expect(req.url.queryParameters['latitude'], '2.321234');
          expect(req.url.queryParameters['longitude'], '111.842345');
          return http.Response(
            jsonEncode({
              'data': {
                'items': [
                  {
                    'facilityId': '123',
                    'name': 'Hall',
                    'latitude': 2.321,
                    'longitude': 111.842,
                    'distanceMeters': 45,
                  },
                ],
              },
            }),
            200,
          );
        }),
        () async => 'test',
      );
      expect((await facilities(api, center)).single.pin.id, '123');
    },
  );
}
