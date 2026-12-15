import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

typedef MapPin = ({String name, LatLng point});

class MapPinPage extends StatefulWidget {
  const MapPinPage({super.key, this.reason, this.latitude, this.longitude});
  final String? reason;
  final double? latitude, longitude;
  @override
  State<MapPinPage> createState() => _MapPinPageState();
}

class _MapPinPageState extends State<MapPinPage> {
  LatLng? point;
  String name = '';
  @override
  Widget build(BuildContext context) {
    final centered = widget.latitude != null && widget.longitude != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Pin on map')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                widget.reason ??
                    (centered
                        ? 'Tap the map to place a pin.'
                        : 'Map starts in Sibu. Tap anywhere to place a pin.'),
              ),
            ),
            Expanded(
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: centered
                      ? LatLng(widget.latitude!, widget.longitude!)
                      : const LatLng(2.32, 111.84),
                  initialZoom: centered ? 16 : 13,
                  onTap: (_, p) {
                    FocusScope.of(context).unfocus();
                    setState(
                      () => point = LatLng(
                        p.latitude.clamp(-90, 90).toDouble(),
                        (p.longitude + 180) % 360 - 180,
                      ),
                    );
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.group4.smart_daily_planner',
                  ),
                  if (point != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: point!,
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
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                    maxLength: 150,
                    decoration: const InputDecoration(
                      labelText: 'Location name',
                      hintText: 'e.g. UTS Library',
                    ),
                    onChanged: (value) => setState(() => name = value.trim()),
                  ),
                  ElevatedButton(
                    onPressed: point == null || name.isEmpty
                        ? null
                        : () => Navigator.pop<MapPin>(context, (
                            name: name,
                            point: point!,
                          )),
                    child: const Text('Confirm location'),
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
