import 'dart:io';
import 'package:flutter_gemma/core/api/flutter_gemma.dart';

/// GemmaService — every on-device Gemma call in the app goes through here.
/// Uses flutter_gemma's Modern API (v0.15.0) against Gemma3n E2B, which is
/// the smallest Gemma variant with vision support (needed for the
/// handwriting-to-text feature). Swap to E4B only if E2B's quality is the
/// bottleneck, not speed — E2B is ~3.1GB vs E4B's ~6.5GB and both need
/// 6GB+ device RAM per the package's own guidance.
///
/// REQUIRED before this works — see docs/GEMMA_SETUP.md:
///  1. Platform setup (iOS min version 16 + entitlements, Android manifest
///     OpenCL entries) — one-time, do this on Day 1.
///  2. A HuggingFace token with access granted to the gated Gemma3n repo,
///     passed into FlutterGemma.initialize() in main.dart.
///  3. Enough free storage + RAM on the demo device for a ~3GB model.
class GemmaService {
  static const _modelUrl =
      'https://huggingface.co/google/gemma-3n-E2B-it-litert-preview/resolve/main/gemma-3n-E2B-it-int4.task';
  static const _modelName = 'gemma-3n-E2B-it-int4.task';

  InferenceModel? _model;
  InferenceChat? _chat;

  bool get isReady => _chat != null;

  /// Downloads the model on first run (one-time, needs connectivity + the
  /// HF token), then loads it into memory. Call this once at app startup,
  /// ideally behind a "Preparing offline AI..." screen with the progress
  /// callback wired to a progress bar — a multi-GB download with no
  /// feedback reads as a frozen app.
  Future<void> loadModel({void Function(int percent)? onDownloadProgress}) async {
    final alreadyInstalled = await FlutterGemma.isModelInstalled(_modelName);

    if (!alreadyInstalled) {
      await FlutterGemma.installModel(modelType: ModelType.gemmaIt)
          .fromNetwork(_modelUrl) // token comes from FlutterGemma.initialize() in main.dart
          .withProgress((progress) => onDownloadProgress?.call(progress))
          .install();
    }

    _model = await FlutterGemma.getActiveModel(
      maxTokens: 2048,
      preferredBackend: PreferredBackend.gpu, // falls back gracefully on unsupported devices
      supportImage: true, // required for the vision/OCR path — see package troubleshooting notes
    );

    _chat = await _model!.createChat(
      supportImage: true,
      systemInstruction:
          'You are an on-device assistant for Nigerian university students. '
          'Be concise. When transcribing handwriting, output only the '
          'transcribed text with no commentary.',
    );
  }

  Future<void> _ensureReady() async {
    if (!isReady) await loadModel();
  }

  /// Handwritten note photo -> plain text. The Library pillar's signature
  /// "wow" feature. Keep the prompt tight — small on-device models follow
  /// short, literal instructions far more reliably than open-ended ones.
  Future<String> imageToText(String imagePath) async {
    await _ensureReady();
    final bytes = await File(imagePath).readAsBytes();

    await _chat!.addQueryChunk(Message.withImage(
      text: 'Transcribe the handwritten text in this image exactly as written. '
          'Output only the transcription, nothing else.',
      imageBytes: bytes,
      isUser: true,
    ));

    final buffer = StringBuffer();
    await for (final response in _chat!.generateChatResponseAsync()) {
      if (response is TextResponse) buffer.write(response.token);
    }
    return buffer.toString().trim();
  }

  /// Natural-language search over a Course Space's cached notes/files.
  /// Runs fully offline once the Course Space is pinned and the model is
  /// loaded. `cachedTexts` should already be narrowed down (e.g. by a cheap
  /// local keyword filter) before hitting this — small on-device models do
  /// best with a tight context window, not a full semester dumped in.
  Future<String> searchCourseSpace(String query, List<String> cachedTexts) async {
    await _ensureReady();
    final context = cachedTexts.take(5).join('\n---\n');

    await _chat!.addQueryChunk(Message.text(
      text: 'Using ONLY the notes below, answer the question. '
          'If the answer isn\'t in the notes, say so — do not make anything up.\n\n'
          'NOTES:\n$context\n\nQUESTION: $query',
      isUser: true,
    ));

    final buffer = StringBuffer();
    await for (final response in _chat!.generateChatResponseAsync()) {
      if (response is TextResponse) buffer.write(response.token);
    }
    return buffer.toString().trim();
  }

  /// Matches an informal, possibly-misspelled query (e.g. "new bldg annex")
  /// against the community-labeled map names for a campus. Deliberately
  /// small prompt + small expected output — this doesn't need heavy
  /// generation, just a best-match pick.
  Future<String?> matchMapLabel(String query, List<String> labelNames) async {
    await _ensureReady();
    if (labelNames.isEmpty) return null;

    await _chat!.addQueryChunk(Message.text(
      text: 'A student searched for "$query" on a campus map. '
          'Pick the single closest match from this list, or reply "NONE" if '
          'nothing is close:\n${labelNames.join(', ')}\n\n'
          'Reply with ONLY the matching name or NONE, nothing else.',
      isUser: true,
    ));

    final buffer = StringBuffer();
    await for (final response in _chat!.generateChatResponseAsync()) {
      if (response is TextResponse) buffer.write(response.token);
    }
    final result = buffer.toString().trim();
    return result == 'NONE' ? null : result;
  }

  Future<void> dispose() async {
    await _model?.close();
    _model = null;
    _chat = null;
  }
}
