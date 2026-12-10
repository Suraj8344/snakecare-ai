# SnakeCare mobile foundation

The portable Flutter source is committed without generated platform runners. After installing Flutter, run `flutter create --platforms=android,ios,web --project-name snakecare_mobile .` once, then `flutter pub get`.

Configuration uses compile-time defines:

```bash
flutter run -d emulator-5554 --dart-define=FIREBASE_ENABLED=true --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

Firebase packages are ready but Firebase is deliberately not initialized until Module 2. At that point, install FlutterFire CLI and run `flutterfire configure` separately for development, staging, and production. Native credentials remain ignored by Git.

## Offline emergency voice and regional shortlist

The Emergency Center has a tap-to-listen command helper for English, Hindi, and Marathi. It uses the operating system speech recognizer in on-device mode and uses an installed local text-to-speech voice. Install the corresponding **offline speech recognition and text-to-speech voice packs** in Android/iOS device settings before relying on voice; availability varies by device. The app does not keep a wake word active, continuously listen, record ambient sound, or listen to cellular/112 calls. If offline speech is missing, use the visible first-aid, location, and call controls.

Supported intents are deliberately limited: read first aid, capture current GPS, save a user-reported sound location (without audio or species classification), open the offline regional shortlist, read an opted-in local emergency summary after a confirmation prompt, and open the phone dialler for 112 after confirmation. The patient summary is saved only after explicit consent in the native encrypted Hive store, is keyed to the signed-in user, may be stale, and can be deleted from the screen. It is not stored in the web build.

The regional screen is an offline occurrence-record shortlist, not a trained snake classifier or habitat suitability model. A user manually chooses the state/district; GPS is not reverse-geocoded to a region in this build. GBIF occurrence counts are records, not abundance or probability. Visual/habitat details and medical significance need expert review; no regional candidate should be treated as a confirmed identification. No snake photos or AI model weights are bundled.

There is no local generative AI model bundled in this project. The offline voice helper is a small, deterministic command router. The emergency-handoff rehearsal also has a limited offline Q&A path that classifies a few English/Hindi/Marathi question patterns and reads only from a handoff snapshot already loaded with consent; it does not generate new medical facts and cannot work if that snapshot was never loaded. A free-form local caller agent would need a separate model/runtime integration, model licensing, model weights and device-performance review. The rehearsal is not connected to ERSS, and the app cannot receive normal cellular call audio.

For presentations, the handoff screen has a separate demo-number field. Type an authorized number and use **Open demo dialler (not 112)**; the actual **Call 112** button remains separate. The runtime field is not persisted. `DEMO_PHONE_NUMBER` can prefill it, but that value becomes part of a compiled demo build, so do not publish that build with a personal number in it.
