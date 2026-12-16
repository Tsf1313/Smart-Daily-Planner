import '../../../../core/widgets/planner_components.dart';
import '../../../../app/app_theme.dart';

import 'dart:async';

import 'saved_locations_page.dart';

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
    this.tileProvider,
  });
  final PlannerClient api;
  final TileProvider? tileProvider;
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
  bool saving = false;
  (LatLng, String)? saved;

  Future<void> savePlace(MapPin pin, String label) async {
    setState(() => saving = true);
    try {
      await widget.api.request('POST', 'saved-locations', {
        'name': label,
        'latitude': pin.point.latitude,
        'longitude': pin.point.longitude,
      });
      if (!mounted) return;
      setState(() => saved = (pin.point, label));
      if (selected == pin && name.text.trim() == label) {
        status('Location saved to favourites.');
      }
    } on Exception {
      if (mounted && selected == pin) {
        FocusScope.of(context).unfocus();
        status('Could not save this location. Tap the bookmark to retry.');
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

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
          : 'Campus facilities within 5 km';
      if (places.isEmpty) {
        status(
          external
              ? 'No named places found within 1 km. You can name this pin.'
              : 'No registered facilities within 5 km. Try Places below.',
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
                              hintText: "Search nearby places",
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
                          leading: const CircleAvatar(
                            backgroundColor: AppColors.primaryLight,
                            foregroundColor: AppColors.primaryDark,
                            child: Icon(Icons.location_on_outlined),
                          ),
                          title: Text(rows[i].pin.name),
                          trailing: const Icon(Icons.chevron_right),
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
        title: const Text('Select Location'),
        actions: [
          ListenableBuilder(
            listenable: name,
            builder: (_, _) {
              final label = name.text.trim();
              final marked = pin != null && saved == (pin.point, label);
              return IconButton(
                tooltip: marked ? 'Location saved' : 'Save location',
                onPressed:
                    busy ||
                        saving ||
                        marked ||
                        pin == null ||
                        label.isEmpty ||
                        label.length > 150
                    ? null
                    : () => savePlace(pin, label),
                icon: saving
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(marked ? Icons.bookmark : Icons.bookmark_border),
              );
            },
          ),
          IconButton(
            tooltip: 'Use current location',
            onPressed: busy ? null : locate,
            icon: const Icon(Icons.my_location),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Column(
                children: [
                  if (!typing)
                    Row(
                      children: [
                        Expanded(
                          child: Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              leading: const Icon(
                                Icons.search,
                                color: AppColors.primaryDark,
                              ),
                              title: const Text(
                                'Search campus facilities',
                                style: TextStyle(fontSize: 13),
                              ),
                              onTap: busy || saving
                                  ? null
                                  : () => search(
                                      pin?.point ?? map.camera.center,
                                      false,
                                    ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Saved locations',
                          icon: const Icon(
                            Icons.bookmarks_outlined,
                            color: AppColors.primaryDark,
                          ),
                          onPressed: busy || saving
                              ? null
                              : () async {
                                  final place = await Navigator.push<MapPin>(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          SavedLocationsPage(api: widget.api),
                                    ),
                                  );
                                  if (mounted && place != null) {
                                    select(place);
                                    setState(
                                      () => saved = (place.point, place.name),
                                    );
                                  }
                                },
                        ),
                      ],
                    ),
                  if (busy) const LinearProgressIndicator(),
                  if (!typing)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          message,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  SizedBox(
                    key: const ValueKey('location-map'),
                    height: typing
                        ? 150
                        : (box.maxHeight - 320).clamp(196.0, 540.0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: FlutterMap(
                        mapController: map,
                        options: MapOptions(
                          initialCenter:
                              pin?.point ?? const LatLng(2.32, 111.84),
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
                            tileProvider: widget.tileProvider,
                            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName:
                                'com.group4.smart_daily_planner',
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
                                    color: AppColors.primary,
                                  ),
                                ),
                            ],
                          ),
                          const Align(
                            alignment: Alignment.bottomRight,
                            child: ColoredBox(
                              color: Colors.white,
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                child: Text(
                                  'flutter_map | © OpenStreetMap contributors',
                                  textAlign: TextAlign.end,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (!typing) ...[
                    if (gps != null)
                      Text(
                        'GPS accuracy ±${accuracy!.round()} m',
                        style: const TextStyle(fontSize: 12),
                      ),
                    const SizedBox(height: 6),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        FilledButton.tonalIcon(
                          icon: const Icon(Icons.school_outlined, size: 18),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: pin == null || busy
                              ? null
                              : () => search(pin.point, false),
                          label: const Text('Facilities · 5 km'),
                        ),
                        FilledButton.tonalIcon(
                          icon: const Icon(Icons.search, size: 18),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: pin == null || busy
                              ? null
                              : () => search(pin.point, true),
                          label: const Text('Places · 1 km'),
                        ),
                      ],
                    ),
                    const Text(
                      'Searching Places shares your rounded pin with Overpass for OpenStreetMap results.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  Padding(
                    key: const ValueKey('location-input'),
                    padding: const EdgeInsets.only(top: 14),
                    child: Column(
                      children: [
                        TextField(
                          controller: name,
                          maxLength: 150,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(
                              Icons.location_on_outlined,
                              color: AppColors.primary,
                            ),
                            labelText: 'Location name',
                            hintText: 'Enter a place or address',
                            counterText: '',
                          ),
                          onChanged: (_) => name.manualEdit(),
                        ),
                        const SizedBox(height: 8),
                        ListenableBuilder(
                          listenable: name,
                          builder: (_, _) => PlannerButton(
                            onPressed:
                                saving ||
                                    pin == null ||
                                    name.text.trim().isEmpty
                                ? null
                                : () => Navigator.pop<MapPin>(context, (
                                    name: name.text.trim(),
                                    point: pin.point,
                                    id: pin.name == name.text.trim()
                                        ? pin.id
                                        : null,
                                  )),
                            child: const Text('Confirm Location'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
