import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/course_space.dart';
import '../services/api_service.dart';
import '../services/local_store.dart';
import '../main.dart' show gemmaService;

class CourseSpaceDetailScreen extends StatefulWidget {
  final String courseSpaceId;
  const CourseSpaceDetailScreen({super.key, required this.courseSpaceId});

  @override
  State<CourseSpaceDetailScreen> createState() => _CourseSpaceDetailScreenState();
}

class _CourseSpaceDetailScreenState extends State<CourseSpaceDetailScreen> {
  final _api = ApiService();
  final _searchController = TextEditingController();

  CourseSpace? _space;
  bool _loading = true;
  bool _offline = false;
  bool _searching = false;
  String? _searchAnswer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final space = await _api.getCourseSpace(widget.courseSpaceId);
      setState(() { _space = space; _offline = false; });
    } catch (e) {
      // No connectivity (or backend unreachable) — fall back to the pinned
      // local copy so the screen still works. This is the whole point of
      // "pin for offline": the detail view shouldn't care which source it's
      // reading from.
      final pinned = await LocalStore.getPinnedCourseSpaces();
      final match = pinned.where((p) => p['id'] == widget.courseSpaceId);
      if (match.isNotEmpty) {
        final manifest = jsonDecode(match.first['manifestJson'] as String) as Map<String, dynamic>;
        setState(() {
          _space = CourseSpace.fromJson(manifest);
          _offline = true;
        });
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Not available offline — connect once to load this Course Space')),
        );
      }
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _uploadFile() async {
    if (_space == null) return;
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'ppt', 'pptx', 'doc', 'docx'],
    );
    if (result == null || result.files.single.path == null) return;

    final file = result.files.single;
    try {
      await _api.uploadFile(courseSpaceId: _space!.id, filePath: file.path!, fileName: file.name);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${file.name} uploaded')));
      }
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Upload failed: $e')));
      }
    }
  }

  Future<void> _openFile(CourseFile file) async {
    final url = Uri.parse('${ApiService.baseUrl}${file.storedPath}');
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open file — check connectivity')),
        );
      }
    }
  }

  /// Gemma-powered search over this Course Space's cached notes. Runs
  /// entirely on-device once the model is loaded — works offline as long as
  /// the Course Space is pinned.
  Future<void> _runSearch() async {
    final query = _searchController.text.trim();
    if (query.isEmpty || _space == null) return;
    setState(() { _searching = true; _searchAnswer = null; });
    try {
      final texts = _space!.notes.map((n) => n.text).where((t) => t.isNotEmpty).toList();
      if (texts.isEmpty) {
        setState(() => _searchAnswer = 'No notes in this Course Space yet to search over.');
        return;
      }
      final answer = await gemmaService.searchCourseSpace(query, texts);
      setState(() => _searchAnswer = answer);
    } catch (e) {
      setState(() => _searchAnswer = 'Search failed: $e');
    } finally {
      setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final space = _space;
    return Scaffold(
      appBar: AppBar(
        title: Text(space != null ? '${space.unitCode} — ${space.title}' : 'Course Space'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : space == null
              ? const Center(child: Text('Not available'))
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    if (_offline)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        margin: const EdgeInsets.only(bottom: 12),
                        color: Colors.amber.shade100,
                        child: const Text('Offline — reading from your pinned copy', textAlign: TextAlign.center),
                      ),
                    Text(space.session, style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 16),

                    // --- Search ---
                    Text('Ask about this course', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            decoration: const InputDecoration(
                              hintText: 'e.g. "what did we cover on entropy?"',
                              border: OutlineInputBorder(),
                            ),
                            onSubmitted: (_) => _runSearch(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          icon: _searching
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.search),
                          onPressed: _searching ? null : _runSearch,
                        ),
                      ],
                    ),
                    if (_searchAnswer != null)
                      Card(
                        margin: const EdgeInsets.only(top: 8),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(_searchAnswer!),
                        ),
                      ),

                    const SizedBox(height: 24),

                    // --- Files ---
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Files', style: Theme.of(context).textTheme.titleMedium),
                        TextButton.icon(
                          icon: const Icon(Icons.upload_file),
                          label: const Text('Upload'),
                          onPressed: _offline ? null : _uploadFile,
                        ),
                      ],
                    ),
                    if (space.files.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Text('No files uploaded yet'),
                      ),
                    ...space.files.map((f) => ListTile(
                          leading: const Icon(Icons.picture_as_pdf_outlined),
                          title: Text(f.originalName),
                          onTap: () => _openFile(f),
                        )),

                    const SizedBox(height: 24),

                    // --- Notes ---
                    Text('Notes (from scanned handwriting)', style: Theme.of(context).textTheme.titleMedium),
                    if (space.notes.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Text('No notes yet — scan one from the Library screen'),
                      ),
                    ...space.notes.map((n) => Card(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          child: ListTile(
                            leading: const Icon(Icons.sticky_note_2_outlined),
                            title: Text(n.text, maxLines: 3, overflow: TextOverflow.ellipsis),
                            subtitle: Text('Added by ${n.addedBy}'),
                          ),
                        )),
                  ],
                ),
    );
  }
}
