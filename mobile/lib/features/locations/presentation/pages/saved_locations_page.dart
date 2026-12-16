import '../../../../core/widgets/empty_state.dart';

import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/planner_client.dart';
import '../../data/nearby.dart';

class SavedLocationsPage extends StatefulWidget {
  const SavedLocationsPage({super.key, required this.api});
  final PlannerClient api;

  @override
  State<SavedLocationsPage> createState() => _SavedLocationsPageState();
}

class _SavedLocationsPageState extends State<SavedLocationsPage> {
  late Future<List<MapPin>> pins = load();
  bool removing = false;

  void reload() {
    final next = load();
    setState(() {
      pins = next;
    });
  }

  Future<List<MapPin>> load() async {
    final data = await widget.api.request('GET', 'saved-locations');
    return [
      for (final row in data['items'])
        (
          id: row['id'] as String,
          name: row['name'] as String,
          point: LatLng(
            (row['latitude'] as num).toDouble(),
            (row['longitude'] as num).toDouble(),
          ),
        ),
    ];
  }

  Future<void> remove(MapPin pin) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove saved location?'),
        content: Text('${pin.name} will stay on existing tasks.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => removing = true);
    try {
      await widget.api.request('DELETE', 'saved-locations/${pin.id}');
      if (mounted) reload();
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not remove this location. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => removing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Saved locations')),
    body: SafeArea(
      child: FutureBuilder<List<MapPin>>(
        future: pins,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: reload,
                child: const Text('Unable to load saved locations. Retry'),
              ),
            );
          }
          final places = snapshot.requireData;
          if (places.isEmpty) {
            return const EmptyState(
              icon: Icons.bookmark_border,
              title: 'No saved locations yet',
              subtitle:
                  'Choose a pin on the map and tap the bookmark to save it.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemCount: places.length,
            itemBuilder: (context, index) {
              final pin = places[index];
              return ListTile(
                tileColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: const Icon(Icons.bookmark, color: Color(0xff4f46e5)),
                title: Text(pin.name),
                subtitle: Text(
                  '${pin.point.latitude.toStringAsFixed(5)}, ${pin.point.longitude.toStringAsFixed(5)}',
                ),
                // A personal bookmark is not an administrator-managed facility.
                onTap: removing
                    ? null
                    : () => Navigator.pop<MapPin>(context, (
                        id: null,
                        name: pin.name,
                        point: pin.point,
                      )),
                trailing: IconButton(
                  tooltip: 'Remove saved location',
                  icon: const Icon(Icons.bookmark_remove_outlined),
                  onPressed: removing ? null : () => remove(pin),
                ),
              );
            },
          );
        },
      ),
    ),
  );
}
