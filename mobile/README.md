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
- Choose **Take photo** and allow camera access, or **Choose from gallery**. Frame the image and select **Check quality**. If the check fails, follow the feedback and select **Retake**. Only a **Good** image can proceed to the simulated DR result.
- **Save and view result** saves the record on this device. Reopen it through **Patient Records**. Restart the app to check persistence.
- **Sync Status** shows the pending count. There is no network sync or backend dependency. **Generate Report** explains that PDF export is pending. The heatmap is a placeholder.

## Quality check

The app decodes the image in a background isolate using the Dart `image` package. It caps input at 16 megapixels and downsizes the long side to at most 512 px. These are prototype thresholds in [quality_config.dart](lib/features/screening/quality_config.dart).

- **Framing** — Find the largest connected region more than 18 levels above the fifth percentile of grayscale brightness. Fill enclosed holes. Require circularity ≥ 0.72, bounding box fill ≤ 92%, frame coverage ≥ 26%, and center offset ≤ 0.15 in normalized frame coordinates.
- **Exposure** — Require mean brightness of 48–210 on a 0–255 scale, with at most 35% of pixels at or below 18 and 20% at or above 245. Measure inside the field, falling back to the frame if the region covers less than 1%.
- **Focus** — Require Laplacian variance ≥ 40 inside the field, excluding its rim.

The weakest measurement sets the score from 0 to 100. An unrecognized field scores zero. A score of 60 or more passes. The existing API and encrypted database use the score divided by 100. These heuristics cannot establish that an image actually shows a retina or is clinically gradable.

To compare thresholds on a folder of public samples, run the OpenCV reference from `mobile/` in a Python virtual environment.

```sh
python -m pip install 'opencv-python-headless>=4.9,<5'
python ../ml/quality/tune_thresholds.py /path/to/samples > metrics.csv
```

## Implementation notes

- Riverpod owns the locale, storage, records, and analysis dependencies. go_router passes in-memory drafts between screens. Changes to the five ARB files in `lib/l10n` require `flutter gen-l10n`.
- The `QualityChecker` measures the input image. The separate `DrClassifier` in `lib/features/screening/analysis.dart` still returns a simulated grade 2 with 91% confidence. Risk and example referral text follow that simulated grade.
- Android CameraX captures in memory. The gallery picker requests local content with read access to the selected item only. The original gallery file stays under the source app's control.
- The first launch generates a random 256-bit key in `flutter_secure_storage`. SQLCipher encrypts patient and screening rows and image chunks in one database. The `image_path` column contains a logical `sqlcipher://images/<uuid>` reference. Records use UUID v4 keys and start with `synced = 0`.
- Backups and screenshots are disabled. Losing the key makes existing data unreadable. Clearing app data or uninstalling removes the local demo records.
