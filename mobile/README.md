# RetinaPulse for Android

RetinaPulse is a CMR Hackfest 4.0 demo. Use fictional registration details and public sample images only. The app does **no medical analysis**.

> Screening aid only. Not a diagnosis. Consult an ophthalmologist.

## Run locally

Use Flutter 3.38.9 (Dart 3.10.8) or a compatible stable SDK, JDK 17 or 21, and an Android SDK with platforms 35 and 36, NDK 28.2.13676358 and CMake 3.22.1. The app supports Android 7.0 (API 24) and later. The first build needs internet access to download open-source development dependencies. The installed app works offline.

1. From this directory, check the Android toolchain and generate translations.

   ```sh
   flutter doctor -v
   flutter pub get
   flutter gen-l10n
   ```

2. Start an Android Virtual Device in Android Studio's Device Manager, or connect a phone with USB debugging enabled. Select its ID from `flutter devices`.

   ```sh
   flutter devices
   flutter run -d emulator-5554
   ```

   Replace `emulator-5554` with your device ID. For live capture, enable an emulated rear camera or webcam in the virtual device settings. For the gallery, copy a public JPEG, PNG, or WebP file of at most 8 MiB to the device's Downloads folder.

3. Run checks from this directory.

   ```sh
   flutter analyze
   flutter test
   ```

## Try the offline demo

- Turn on airplane mode. Pick English, हिन्दी, मराठी, తెలుగు, or ಕನ್ನಡ from the language menu. The selection applies for the session.
- Choose **New Screening** and enter fictional details. Phone and HbA1c can be blank. A diabetes duration of 0 is valid.
- Choose **Take photo** and allow camera access, or **Choose from gallery**. Frame the image and select **Check quality**. You can change the image before saving.
- **Save and view result** saves the record on this device. Reopen it through **Patient Records**. Restart the app to check persistence.
- **Sync Status** shows the pending count. There is no network sync or backend dependency. **Generate Report** explains that PDF export is pending. The heatmap is a placeholder.

## Implementation notes

- Riverpod owns the locale, storage, records, and analysis dependencies. go_router passes in-memory drafts between screens. Changes to the five ARB files in `lib/l10n` require `flutter gen-l10n`.
- The replaceable `QualityChecker` and `DrClassifier` in `lib/features/screening/analysis.dart` return fixed demonstration values for every input (86% quality, grade 2, 91% confidence). Risk and example referral text follow the displayed grade.
- Android CameraX captures in memory. The gallery picker requests local content with read access to the selected item only. The original gallery file stays under the source app's control.
- The first launch generates a random 256-bit key in `flutter_secure_storage`. SQLCipher encrypts patient and screening rows and image chunks in one database. The `image_path` column contains a logical `sqlcipher://images/<uuid>` reference. Records use UUID v4 keys and start with `synced = 0`.
- Backups and screenshots are disabled. Losing the key makes existing data unreadable. Clearing app data or uninstalling removes the local demo records.
