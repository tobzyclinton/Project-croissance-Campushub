# Gemma Setup — Do This First, Day 1

`flutter_gemma` (v0.15.0) wraps Google AI Edge / MediaPipe LLM Inference + LiteRT-LM to run
Gemma3n on-device. It needs real platform configuration before `flutter run` will work — this
isn't optional boilerplate, the app will crash or fail to load the model without it.

## 1. Get HuggingFace access (do this today, approval can take time)

Gemma3n is a **gated** model on HuggingFace.

1. Create a free account at https://huggingface.co if you don't have one.
2. Visit https://huggingface.co/google/gemma-3n-E2B-it-litert-preview and click **"Request Access"**.
   Approval is usually near-instant but budget time for it anyway.
3. Generate a token at https://huggingface.co/settings/tokens (read access is enough).
4. Run the app with the token injected at build time — **never commit it**:
   ```bash
   flutter run --dart-define=HUGGINGFACE_TOKEN=hf_xxxxxxxxxxxx
   ```
   For anything beyond your own local testing, use the `config.json` pattern instead:
   ```bash
   cp config.json.example config.json   # fill in HUGGINGFACE_TOKEN, then:
   flutter run --dart-define-from-file=config.json
   ```
   Add `config.json` to `.gitignore` (already covered in the repo-root `.gitignore`).

## 2. iOS setup

In `ios/Podfile`:
```ruby
platform :ios, '16.0'   # MediaPipe GenAI requires this minimum
use_frameworks! :linkage => :static
```

In `ios/Runner/Info.plist`:
```xml
<key>UIFileSharingEnabled</key>
<true/>
<key>NSLocalNetworkUsageDescription</key>
<string>This app requires local network access for model inference services.</string>
```

In `ios/Runner/Runner.entitlements` (create both Debug and Release variants — required for the
~3GB model to fit in memory):
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.developer.kernel.extended-virtual-addressing</key>
    <true/>
    <key>com.apple.developer.kernel.increased-memory-limit</key>
    <true/>
    <key>com.apple.developer.kernel.increased-debugging-memory-limit</key>
    <true/>
</dict>
</plist>
```

Then: `cd ios && pod install --repo-update`

## 3. Android setup

In `android/app/src/main/AndroidManifest.xml`, just above the closing `</application>` tag
(needed for GPU acceleration — skip only if you're deliberately staying CPU-only):
```xml
<uses-native-library android:name="libOpenCL.so" android:required="false"/>
<uses-native-library android:name="libOpenCL-car.so" android:required="false"/>
<uses-native-library android:name="libOpenCL-pixel.so" android:required="false"/>
```

Android only ships the `.task` model format fully on `arm64-v8a`. For the hackathon, just test on
an arm64 device/emulator and don't worry about broader ABI support.

## 4. Verify before building anything else

1. `flutter pub get`
2. Run on a **physical device** if at all possible — the Gemma3n vision path is most reliable on
   real hardware, not simulators/emulators (iOS Simulator in particular is CPU-only with a memory
   cap that struggles with multimodal models).
3. Launch the app, watch the `ModelLoadingGate` screen download and load the model.
4. First real checkpoint: does a plain text prompt come back? Then: does a photographed
   handwritten note get transcribed? Don't move on to feature work until both work once.

## Fallback plan if the gated download is a blocker on demo day

- Bundle the model as a Flutter/native asset (`fromAsset()` / `fromBundled()` in
  `gemma_service.dart`'s TODOs) so the app never depends on live internet or HF auth at demo time.
  Download it once ahead of time, ship it inside the app package.
- If E2B (~3.1GB) is too slow to bundle/test with on your hardware, temporarily swap to
  **Gemma 3 270M** (`ModelType.gemmaIt`, ~300MB, also gated but much faster to iterate with) for
  UI/plumbing work, and only swap back to Gemma3n E2B for the vision-dependent Library demo path —
  Gemma 3 270M has no vision support, so it can't replace it for OCR, only for text-only testing.
