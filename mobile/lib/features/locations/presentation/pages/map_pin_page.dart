import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/planner_client.dart';
import '../../data/nearby.dart';
import '../../data/place_name.dart';
export '../../data/nearby.dart' show MapPin;

class MapPinPage extends StatefulWidget {
  const MapPinPage({
    super.key,
    required this.api,
    required this.locateOnOpen,
    this.latitude,
    this.longitude,
    this.initialName,
    this.initialId,
  });
  final PlannerClient api;
  final bool locateOnOpen;
  final double? latitude, longitude;
  final String? initialName, initialId;
  @override
  State<MapPinPage> createState() => _MapPinPageState();
}

class _MapPinPageState extends State<MapPinPage> {
  final map = MapController();
  final name = PlaceNameController();
  final client = http.Client();
  MapPin? selected;
  LatLng? gps;
  double? accuracy;
  bool busy = false;
  String message = 'Map starts in Sibu. Tap a point or use GPS.';
  int generation = 0;
  @override
  void initState() {
    super.initState();
    if (widget.latitude != null && widget.longitude != null) {
      name.text = widget.initialName ?? '';
      if (name.text == 'Current location') {
        name.suggest(LatLng(widget.latitude!, widget.longitude!));
      }
      selected = (
        id: widget.initialId,
        name: name.text,
        point: LatLng(widget.latitude!, widget.longitude!),
      );
      message = 'Saved location. Tap the map to change it.';
    }
    if (widget.locateOnOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) locate();
      });
    }
  }

  @override
  void dispose() {
    client.close();
    name.dispose();
    map.dispose();
    super.dispose();
  }

  void select(MapPin pin, {bool move = true}) {
    generation++;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = false;
      selected = pin;
      name.usePin(pin.point, pin.name);
      message =
          'Pin at ${pin.point.latitude.toStringAsFixed(5)}, ${pin.point.longitude.toStringAsFixed(5)}';
    });
    if (move) map.move(pin.point, 17);
  }

  void status(String text, {bool loading = false}) {
    setState(() {
      message = text;
      busy = loading;
    });
  }

  Future<void> locate() async {
    final key = ++generation;
    status('Finding device location…', loading: true);
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!mounted || generation != key) return;
      if (!enabled) {
        status('Turn on Android Location and try again, or tap the map.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (!mounted || generation != key) return;
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (!mounted || generation != key) return;
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        status('Allow location in Android settings or tap the map.');
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted || generation != key) return;
      if (DateTime.now().difference(pos.timestamp) >
          const Duration(minutes: 2)) {
        status(
          'GPS reading is stale. Set the emulator location or retry outdoors.',
        );
        return;
      }
      gps = LatLng(pos.latitude, pos.longitude);
      accuracy = pos.accuracy;
      select((id: null, name: '', point: gps!));
      await search(gps!, false);
    } on TimeoutException {
      if (mounted && key == generation) {
        status('GPS timed out. Set the emulator location or tap the map.');
      }
    } on Exception {
      if (mounted && key == generation) {
        status('GPS unavailable. Check Android location settings.');
      }
    }
  }

  Future<void> search(LatLng center, bool external) async {
    final key = ++generation;
    status('Searching near the pin…', loading: true);
    try {
      final places = external
          ? await publicPlaces(client, center)
          : await facilities(widget.api, center);
      if (!mounted || key != generation) return;
      final title = external
          ? 'OpenStreetMap within 1 km'
          : 'Registered facilities within 5 km';
      if (places.isEmpty) {
        status(
          external
              ? 'No named places found within 1 km. You can name this pin.'
              : 'No registered facilities within 5 km. Try OpenStreetMap below.',
        );
        return;
      }
      status('${places.length} places found. Choose one or keep the pin.');
      final choice = await showModalBottomSheet<MapPin>(
        context: context,
        builder: (ctx) {
          String filter = '';
          return StatefulBuilder(
            builder: (context, update) {
              final rows = places
                  .where((e) => e.pin.name.toLowerCase().contains(filter))
                  .toList();
              return SafeArea(
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: TextField(
                            decoration: InputDecoration(
                              labelText: title,
                              prefixIcon: const Icon(Icons.search),
                            ),
                            onChanged: (v) =>
                                update(() => filter = v.trim().toLowerCase()),
                          ),
                        ),
                      ),
                      if (rows.isEmpty)
                        const SliverToBoxAdapter(
                          child: ListTile(title: Text('No matching names')),
                        ),
                      SliverList.builder(
                        itemCount: rows.length,
                        itemBuilder: (_, i) => ListTile(
                          title: Text(rows[i].pin.name),
                          subtitle: Text(
                            '${rows[i].meters.round()} m from search point',
                          ),
                          onTap: () => Navigator.pop(ctx, rows[i].pin),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
        isScrollControlled: true,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .8,
        ),
      );
      if (mounted && choice != null) select(choice);
    } on Exception {
      if (mounted && generation == key) {
        status(
          external
              ? 'OpenStreetMap search unavailable. Keep the pin or retry later.'
              : 'Facility search failed. You can still use this pin.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pin = selected;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Select location'),
        actions: [
          IconButton(
            tooltip: 'Use current location',
            onPressed: busy ? null : locate,
            icon: const Icon(Icons.my_location),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (busy) const LinearProgressIndicator(),
            Padding(padding: const EdgeInsets.all(8), child: Text(message)),
            Expanded(
              child: FlutterMap(
                mapController: map,
                options: MapOptions(
                  initialCenter: pin?.point ?? const LatLng(2.32, 111.84),
                  initialZoom: pin == null ? 13 : 16,
                  onTap: (_, p) => select((
                    id: null,
                    name: '',
                    point: LatLng(
                      p.latitude.clamp(-90, 90).toDouble(),
                      (p.longitude + 180) % 360 - 180,
                    ),
                  ), move: false),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.group4.smart_daily_planner',
                  ),
                  MarkerLayer(
                    markers: [
                      if (gps != null)
                        Marker(
                          point: gps!,
                          child: const Icon(
                            Icons.my_location,
                            color: Colors.blue,
                          ),
                        ),
                      if (pin != null && pin.point != gps)
                        Marker(
                          point: pin.point,
                          alignment: Alignment.topCenter,
                          width: 40,
                          height: 40,
                          child: const Icon(
                            Icons.location_pin,
                            size: 40,
                            color: Colors.red,
                          ),
                        ),
                    ],
                  ),
                  const SimpleAttributionWidget(
                    source: Text('OpenStreetMap contributors'),
                  ),
                ],
              ),
            ),
            if (MediaQuery.viewInsetsOf(context).bottom == 0) ...[
              if (gps != null)
                Text(
                  'Device GPS ±${accuracy!.round()} m · ${gps!.latitude.toStringAsFixed(5)}, ${gps!.longitude.toStringAsFixed(5)}',
                  style: const TextStyle(fontSize: 12),
                ),
              Wrap(
                children: [
                  TextButton(
                    onPressed: pin == null || busy
                        ? null
                        : () => search(pin.point, false),
                    child: const Text('Facilities · 5 km'),
                  ),
                  TextButton(
                    onPressed: pin == null || busy
                        ? null
                        : () => search(pin.point, true),
                    child: const Text('OpenStreetMap · 1 km'),
                  ),
                ],
              ),
              const Text(
                'OpenStreetMap search shares the rounded pin with Overpass.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11),
              ),
            ],
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  TextField(
                    controller: name,
                    maxLength: 150,
                    decoration: const InputDecoration(
                      labelText: 'Location name',
                      hintText: 'Enter a place or address',
                      counterText: '',
                    ),
                    onChanged: (_) => name.manualEdit(),
                  ),
                  const SizedBox(height: 8),
                  ListenableBuilder(
                    listenable: name,
                    builder: (_, _) => ElevatedButton(
                      onPressed: pin == null || name.text.trim().isEmpty
                          ? null
                          : () => Navigator.pop<MapPin>(context, (
                              name: name.text.trim(),
                              point: pin.point,
                              id: pin.name == name.text.trim() ? pin.id : null,
                            )),
                      child: const Text('Confirm location'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
