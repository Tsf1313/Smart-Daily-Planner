import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:latlong2/latlong.dart';

Future<String?> lookupName(LatLng point) async {
  const channel = MethodChannel('smartplan/location');
  final rows = await channel.invokeListMethod<dynamic>('placeName', {
    'latitude': point.latitude,
    'longitude': point.longitude,
  });
  if (rows == null) return null;
  String? fallback;
  for (final row in rows.whereType<List>()) {
    if (row.length != 5) continue;
    final street = row[3]?.toString().trim();
    final town = row[4]?.toString().trim();
    for (final value in row.take(2).whereType<String>()) {
      final text = value.trim();
      if (text.isNotEmpty &&
          text.length <= 150 &&
          text != street &&
          text != town &&
          !RegExp(r'^[0-9\s.,/+\-]+$').hasMatch(text)) {
        return text;
      }
    }
    for (final value in [row[2], street, town].whereType<String>()) {
      if (value.trim().isNotEmpty && value.length <= 150) {
        fallback ??= value.trim();
      }
    }
  }
  return fallback;
}

// Each selection owns its lookup. User input always wins over a late result.
class PlaceNameController extends TextEditingController {
  PlaceNameController({this.lookup = lookupName});
  final Future<String?> Function(LatLng) lookup;
  int revision = 0;
  Timer? timer;
  void manualEdit() {
    revision++;
    timer?.cancel();
  }

  void usePin(LatLng point, String label) {
    manualEdit();
    text = label;
    if (label.isEmpty) suggest(point);
  }

  void suggest(LatLng point) {
    manualEdit();
    final current = revision;
    timer = Timer(const Duration(milliseconds: 350), () async {
      try {
        final result = await lookup(point).timeout(const Duration(seconds: 6));
        if (current == revision && result != null) {
          text = result;
        }
      } on Exception {
        // Offline devices and images without a geocoder still accept manual names.
      }
    });
  }

  @override
  void dispose() {
    manualEdit();
    super.dispose();
  }
}
