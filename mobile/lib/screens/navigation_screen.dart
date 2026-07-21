import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Demo-zone map: pre-cache tiles for ONE small area (e.g. one faculty block)
/// rather than a whole campus — judges only need to see the labeling +
/// search mechanic work, not full coverage. See docs/ARCHITECTURE.md for the
/// offline tile caching approach (flutter_map + a bundled MBTiles/tile cache
/// plugin, not the live Google Maps SDK).
class NavigationScreen extends StatefulWidget {
  const NavigationScreen({super.key});

  @override
  State<NavigationScreen> createState() => _NavigationScreenState();
}

class _NavigationScreenState extends State<NavigationScreen> {
  final _searchController = TextEditingController();
  final MapController _mapController = MapController();

  // TODO: replace with labels pulled from LocalStore's cached map manifest
  final List<Map<String, dynamic>> _labels = [
    {'name': 'New Building Annex 2', 'lat': 6.5185, 'lng': 3.3968},
    {'name': 'Behind Fine Arts', 'lat': 6.5190, 'lng': 3.3970},
  ];

  void _search(String query) {
    // TODO: replace naive contains() match with GemmaService.matchMapLabel
    // for fuzzy/informal-language matching ("annex" -> "New Building Annex 2").
    final match = _labels.where(
      (l) => (l['name'] as String).toLowerCase().contains(query.toLowerCase()),
    );
    if (match.isNotEmpty) {
      final loc = match.first;
      _mapController.move(LatLng(loc['lat'], loc['lng']), 18);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Navigate')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                labelText: 'Search a campus spot',
                hintText: 'e.g. "annex" or "behind fine arts"',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () => _search(_searchController.text),
                ),
              ),
              onSubmitted: _search,
            ),
          ),
          Expanded(
            child: FlutterMap(
              mapController: _mapController,
              options: const MapOptions(
                initialCenter: LatLng(6.5185, 3.3968), // demo zone center
                initialZoom: 17,
              ),
              children: [
                TileLayer(
                  // TODO: point at a locally bundled/cached tile source for true
                  // offline use (e.g. an MBTiles file served locally) instead of
                  // a live tile server, before the actual offline demo.
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.campushub.app',
                ),
                MarkerLayer(
                  markers: _labels
                      .map((l) => Marker(
                            point: LatLng(l['lat'], l['lng']),
                            width: 160,
                            height: 40,
                            child: Column(
                              children: [
                                const Icon(Icons.location_pin, color: Colors.red),
                                Text(l['name'], style: const TextStyle(fontSize: 10)),
                              ],
                            ),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add_location_alt),
        onPressed: () {
          // TODO: drop-a-pin flow -> POST /map/campuses/:id/labels
          // Remember the server enforces the density lock (LOCK_THRESHOLD) —
          // handle the 423 "labeling closed" response gracefully in the UI.
        },
      ),
    );
  }
}
