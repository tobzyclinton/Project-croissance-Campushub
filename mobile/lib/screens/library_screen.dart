import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/course_space.dart';
import '../services/api_service.dart';
import '../services/local_store.dart';
import '../main.dart' show gemmaService;
import 'course_space_detail_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _api = ApiService();
  List<CourseSpace> _spaces = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final spaces = await _api.listCourseSpaces();
      setState(() => _spaces = spaces);
    } catch (e) {
      // Online fetch failed — fall back to whatever's pinned locally.
      final pinned = await LocalStore.getPinnedCourseSpaces();
      setState(() {
        _error = 'Offline — showing pinned Course Spaces only';
        _spaces = pinned
            .map((p) => CourseSpace(
                  id: p['id'],
                  unitCode: p['unitCode'],
                  session: p['session'],
                  title: p['title'],
                  files: [],
                  notes: [],
                  pinnedOffline: true,
                ))
            .toList();
      });
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _pinForOffline(CourseSpace space) async {
    final manifest = await _api.offlineManifest(space.id);
    await LocalStore.pinCourseSpace(manifest);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${space.unitCode} pinned for offline access')),
      );
    }
  }

  /// The Library pillar's signature "wow" moment: photograph a handwritten
  /// note, transcribe it on-device with Gemma, and attach it to a Course
  /// Space — no cloud OCR, no data cost, works with zero connectivity once
  /// the model is loaded.
  Future<void> _captureHandwrittenNote(CourseSpace space) async {
    final picker = ImagePicker();
    final photo = await picker.pickImage(source: ImageSource.camera, imageQuality: 85);
    if (photo == null) return;
    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(children: [
          CircularProgressIndicator(),
          SizedBox(width: 16),
          Expanded(child: Text('Transcribing on-device…')),
        ]),
      ),
    );

    try {
      final text = await gemmaService.imageToText(photo.path);
      if (!mounted) return;
      Navigator.pop(context); // close progress dialog

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Transcribed text'),
          content: SingleChildScrollView(child: Text(text)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Discard')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save to Course Space')),
          ],
        ),
      );

      if (confirmed == true) {
        await _api.syncNote(courseSpaceId: space.id, text: text, addedBy: 'me'); // TODO: real user id
        if (mounted) _load();
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // close progress dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Transcription failed: $e')),
        );
      }
    }
  }

  Future<void> _createCourseSpace() async {
    final unitCodeController = TextEditingController();
    final sessionController = TextEditingController(text: '2025/2026 Harmattan');
    final titleController = TextEditingController();

    final created = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('New Course Space'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: unitCodeController,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Unit code (e.g. CSC301)'),
            ),
            TextField(
              controller: sessionController,
              decoration: const InputDecoration(labelText: 'Session'),
            ),
            TextField(
              controller: titleController,
              decoration: const InputDecoration(labelText: 'Title (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Create')),
        ],
      ),
    );

    if (created != true || unitCodeController.text.trim().isEmpty) return;

    try {
      await _api.createCourseSpace(
        unitCode: unitCodeController.text.trim().toUpperCase(),
        session: sessionController.text.trim(),
        title: titleController.text.trim().isEmpty
            ? unitCodeController.text.trim().toUpperCase()
            : titleController.text.trim(),
        createdBy: 'me', // TODO: real user id
      );
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create Course Space — check your connection')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Library'), actions: [
        IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
      ]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_error != null)
                  Container(
                    width: double.infinity,
                    color: Colors.amber.shade100,
                    padding: const EdgeInsets.all(8),
                    child: Text(_error!, textAlign: TextAlign.center),
                  ),
                Expanded(
                  child: ListView.builder(
                    itemCount: _spaces.length,
                    itemBuilder: (context, i) {
                      final s = _spaces[i];
                      return ListTile(
                        leading: const Icon(Icons.folder_special),
                        title: Text('${s.unitCode} — ${s.title}'),
                        subtitle: Text(s.session),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => CourseSpaceDetailScreen(courseSpaceId: s.id)),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.camera_alt_outlined),
                              tooltip: 'Scan a handwritten note',
                              onPressed: () => _captureHandwrittenNote(s),
                            ),
                            s.pinnedOffline
                                ? const Icon(Icons.offline_pin, color: Colors.green)
                                : IconButton(
                                    icon: const Icon(Icons.download_for_offline_outlined),
                                    onPressed: () => _pinForOffline(s),
                                  ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('New Course Space'),
        onPressed: _createCourseSpace,
      ),
    );
  }
}