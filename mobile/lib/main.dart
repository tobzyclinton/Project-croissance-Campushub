import 'package:flutter/material.dart';
import 'package:flutter_gemma/core/api/flutter_gemma.dart';
import 'screens/library_screen.dart';
import 'screens/timetable_screen.dart';
import 'screens/navigation_screen.dart';
import 'services/gemma_service.dart';

// Shared across the app — screens pull this instead of creating their own,
// so the model is only ever loaded into memory once.
final gemmaService = GemmaService();

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Gemma3n is a gated HuggingFace model. Get a token from
  // https://huggingface.co/settings/tokens, request access to
  // google/gemma-3n-E2B-it-litert-preview, then run with:
  //   flutter run --dart-define=HUGGINGFACE_TOKEN=hf_xxx
  // Never commit a real token — see docs/GEMMA_SETUP.md for the config.json
  // pattern used for anything beyond local dev.
  const hfToken = String.fromEnvironment('HUGGINGFACE_TOKEN');
  FlutterGemma.initialize(
    huggingFaceToken: hfToken.isNotEmpty ? hfToken : null,
    maxDownloadRetries: 10,
  );

  runApp(const CampusHubApp());
}

class CampusHubApp extends StatelessWidget {
  const CampusHubApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CampusHub',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF1E7A46), // campus green, tweak to your branding
        useMaterial3: true,
      ),
      home: const ModelLoadingGate(),
    );
  }
}

/// Shown once at startup: downloads (first run only) and loads Gemma3n
/// before handing off to the main tabs. This is the moment that makes or
/// breaks the demo — a multi-GB download with no feedback looks like a
/// crash. Pre-warm this on the demo device well before you're on stage;
/// consider bundling the model as an asset (see docs/GEMMA_SETUP.md) if
/// live-venue wifi can't be trusted on the day.
class ModelLoadingGate extends StatefulWidget {
  const ModelLoadingGate({super.key});

  @override
  State<ModelLoadingGate> createState() => _ModelLoadingGateState();
}

class _ModelLoadingGateState extends State<ModelLoadingGate> {
  int _progress = 0;
  String _status = 'Preparing on-device AI…';
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await gemmaService.loadModel(
        onDownloadProgress: (p) => setState(() {
          _progress = p;
          _status = 'Downloading Gemma model… $p%';
        }),
      );
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const RootTabs()),
        );
      }
    } catch (e) {
      setState(() {
        _failed = true;
        _status = 'Could not load the on-device model: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!_failed) ...[
                CircularProgressIndicator(value: _progress > 0 ? _progress / 100 : null),
                const SizedBox(height: 16),
              ] else
                const Icon(Icons.error_outline, size: 40, color: Colors.red),
              Text(_status, textAlign: TextAlign.center),
              if (_failed) ...[
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => setState(() {
                    _failed = false;
                    _status = 'Retrying…';
                    _load();
                  }),
                  child: const Text('Retry'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class RootTabs extends StatefulWidget {
  const RootTabs({super.key});

  @override
  State<RootTabs> createState() => _RootTabsState();
}

class _RootTabsState extends State<RootTabs> {
  int _index = 0;

  final _screens = const [
    LibraryScreen(),
    TimetableScreen(),
    NavigationScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.menu_book), label: 'Library'),
          NavigationDestination(icon: Icon(Icons.calendar_month), label: 'Timetable'),
          NavigationDestination(icon: Icon(Icons.map), label: 'Navigate'),
        ],
      ),
    );
  }
}
