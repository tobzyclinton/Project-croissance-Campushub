import 'package:flutter/material.dart';
import '../services/api_service.dart';

class TimetableScreen extends StatefulWidget {
  const TimetableScreen({super.key});

  @override
  State<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends State<TimetableScreen> {
  final _api = ApiService();
  final _codeController = TextEditingController();

  // Local-first: reminders are scheduled on-device via flutter_local_notifications
  // regardless of connectivity. Sync to the backend is only needed for the
  // share-code/adopt flow between students.
  final List<Map<String, dynamic>> _entries = [
    {'unitCode': 'CSC301', 'day': 'Mon', 'startTime': '09:00', 'endTime': '11:00', 'venue': 'LT1'},
  ];

  Future<void> _adoptFromCode() async {
    final code = _codeController.text.trim().toUpperCase();
    if (code.isEmpty) return;
    try {
      final result = await _api.adoptTimetable(shareCode: code, newOwnerId: 'me'); // TODO: real user id
      setState(() {
        _entries
          ..clear()
          ..addAll(List<Map<String, dynamic>>.from(result['entries']));
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Timetable adopted!')),
        );
      }
      // TODO: schedule local notifications for each entry via
      // flutter_local_notifications — this is what keeps reminders firing offline.
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not adopt — check the code or your connection')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Timetable')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _codeController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Have a share code?',
                      hintText: 'e.g. APWBYC',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(onPressed: _adoptFromCode, child: const Text('Adopt')),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _entries.length,
              itemBuilder: (context, i) {
                final e = _entries[i];
                return ListTile(
                  leading: const Icon(Icons.schedule),
                  title: Text('${e['unitCode']} — ${e['day']} ${e['startTime']}-${e['endTime']}'),
                  subtitle: Text('Venue: ${e['venue']}'),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.share),
        label: const Text('Share mine'),
        onPressed: () async {
          final tt = await _api.createTimetable(
            ownerId: 'me', // TODO: real user id
            title: 'My Timetable',
            entries: _entries,
          );
          if (mounted) {
            showDialog(
              context: context,
              builder: (_) => AlertDialog(
                title: const Text('Share this code'),
                content: SelectableText(
                  tt['shareCode'],
                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                ),
                actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Done'))],
              ),
            );
          }
        },
      ),
    );
  }
}
