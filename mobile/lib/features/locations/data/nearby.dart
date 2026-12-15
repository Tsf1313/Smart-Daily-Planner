import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../../core/network/planner_client.dart';

typedef MapPin = ({String? id, String name, LatLng point});
typedef Nearby = ({MapPin pin, double meters});

Future<List<Nearby>> facilities(PlannerClient api, LatLng center) async {
  final data = await api.request(
    'GET',
    'facilities?latitude=${center.latitude}&longitude=${center.longitude}&radiusMeters=5000',
  );
  return [
    for (final r in data['items'])
      (
        pin: (
          id: r['facilityId'] as String,
          name: r['name'] as String,
          point: LatLng(
            (r['latitude'] as num).toDouble(),
            (r['longitude'] as num).toDouble(),
          ),
        ),
        meters: (r['distanceMeters'] as num).toDouble(),
      ),
  ]..sort((a, b) => a.meters.compareTo(b.meters));
}

// The public lookup receives only a rounded map centre, never an API token.
Future<List<Nearby>> publicPlaces(http.Client client, LatLng center) async {
  final area =
      'around:1100,${center.latitude.toStringAsFixed(3)},${center.longitude.toStringAsFixed(3)}';
  final response = await client
      .post(
        Uri.https('overpass-api.de', '/api/interpreter'),
        headers: {
          'User-Agent':
              'SmartDailyPlanner/1.0 (github.com/Tsf1313/Smart-Daily-Planner)',
        },
        body: {
          'data':
              '[out:json][timeout:12];(nwr($area)[name][amenity];nwr($area)[name][shop];nwr($area)[name][leisure];nwr($area)[name][building];);out center 300;',
        },
      )
      .timeout(const Duration(seconds: 18));
  if (response.statusCode != 200) {
    throw http.ClientException('Map service unavailable');
  }
  final data = jsonDecode(utf8.decode(response.bodyBytes));
  if (data['remark'] != null) {
    throw const FormatException('Incomplete map results');
  }
  final results = <Nearby>[];
  for (final row in data['elements']) {
    final coords = row['center'] ?? row;
    final name = row['tags']?['name']?.toString().trim() ?? '';
    if (name.isEmpty ||
        name.length > 150 ||
        coords['lat'] is! num ||
        coords['lon'] is! num) {
      continue;
    }
    final point = LatLng(
      (coords['lat'] as num).toDouble(),
      (coords['lon'] as num).toDouble(),
    );
    final meters = const Distance()(center, point);
    if (meters <= 1000) {
      results.add((pin: (id: null, name: name, point: point), meters: meters));
    }
  }
  results.sort((a, b) => a.meters.compareTo(b.meters));
  final unique = <Nearby>[];
  for (final r in results) {
    if (!unique.any(
      (u) =>
          u.pin.name == r.pin.name &&
          const Distance()(u.pin.point, r.pin.point) < 30,
    )) {
      unique.add(r);
    }
  }
  return unique;
}
