import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:smart_daily_planner/features/locations/data/place_name.dart';

void main() {
  const pin = LatLng(2.34116, 111.84362);
  testWidgets(
    'prefers a named campus over a house number and falls back to the address',
    (tester) async {
      const channel = MethodChannel('smartplan/location');
      final rows = <List<String?>>[
        ['12', null, '12, Main Road, Sibu', 'Main Road', 'Sibu'],
        ['University of Technology Sarawak', null, null, null, 'Sibu'],
      ];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        expect(call.arguments['latitude'], pin.latitude);
        return rows;
      });
      expect(await lookupName(pin), 'University of Technology Sarawak');
      rows.removeLast();
      expect(await lookupName(pin), '12, Main Road, Sibu');
    },
  );
  testWidgets('manual labels and selected facilities survive late lookups', (
    tester,
  ) async {
    final pending = Completer<String?>();
    final c = PlaceNameController(lookup: (_) => pending.future);
    c.usePin(pin, '');
    await tester.pump(const Duration(milliseconds: 400));
    c.text = 'UTS Library';
    c.manualEdit();
    pending.complete('Main Road');
    await tester.pump();
    expect(c.text, 'UTS Library');
    c.usePin(pin, 'Hall');
    await tester.pump(const Duration(seconds: 1));
    expect(c.text, 'Hall');
    c.dispose();
  });
  testWidgets('unnamed pin receives the device suggestion', (tester) async {
    final c = PlaceNameController(lookup: (_) async => 'Library');
    c.usePin(pin, '');
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.text, 'Library');
    c.dispose();
  });
}
