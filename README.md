# Background Upload Demo (Flutter)

This sample shows **background video upload** with **progress notifications** using:

- [`background_downloader`](https://pub.dev/packages/background_downloader) — uses native background APIs (`NSURLSession` on iOS, `WorkManager` on Android)
- [`flutter_local_notifications`](https://pub.dev/packages/flutter_local_notifications) — shows progress & completion notifications

## Quick Start

```bash
# 1) Create a new Flutter app
flutter create background_upload_demo
cd background_upload_demo

# 2) Replace files with the ones in this ZIP
#   - Overwrite pubspec.yaml
#   - Put lib/main.dart into the lib/ folder

# 3) Get packages
flutter pub get

# 4) iOS: open in Xcode to enable Background Modes (see below)
open ios/Runner.xcworkspace

# 5) Run
flutter run
```

## iOS Setup (Xcode)

1. Go to **Signing & Capabilities** → **+ Capability** → **Background Modes**
2. Check:
   - Background fetch
   - Background processing
   - Background transfers (a.k.a. "Background fetch / processing / remote notifications")
3. Optional in `Info.plist` (if you use remote notifications or network constraints):
   ```xml
   <key>UIBackgroundModes</key>
   <array>
     <string>fetch</string>
     <string>processing</string>
     <string>remote-notification</string>
   </array>
   ```

## Android Setup

Add these permissions to `android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
<!-- Android 13+ (Tiramisu) runtime permission for notifications -->
<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
```

> The code requests notification permission on Android 13+ at startup.

## Test Notes

- The demo creates a **5MB dummy file** and uploads to `https://httpbin.org/post`.
- Replace the URL with your API endpoint and adjust:
  - `fieldname`
  - headers (e.g., `Authorization`)
  - extra `data` parameters
- Upload continues in background. On **Android**, you'll see a foreground service notification.
- On **iOS**, you'll receive local notifications during progress changes; iOS doesn't allow persistent progress bars like Android.

## Troubleshooting

- Make sure to run a **physical device** for large background tasks (emulators can kill background quicker).
- On iOS, ensure Background Modes are enabled; otherwise the OS may suspend uploads.
- For production, consider exponential backoff/retry and handling network constraints.
