# skdulr (Flutter / Dart)

Android version of the skdulr planner: Agenda, Day plan (hourly), Month, Home-screen widgets preview, and Light/Dark/System appearance. Tasks are stored on the device.

## Get the APK (no installs needed)
1. Push this folder to a GitHub repository (`main` branch).
2. Open the **Actions** tab, run **Build APK** (it also runs on every push).
3. When it finishes, download `skdulr-apk` from the run page and unzip it to get `app-release.apk`.

## Build locally
```bash
flutter create --platforms=android --org com.skdulr --project-name skdulr .   # generates android/ (keep our lib/ and pubspec.yaml)
flutter pub get
flutter build apk --release
```
Output: `build/app/outputs/flutter-apk/app-release.apk`

## Not yet ported from the web version
Reminders with sound/vibration (needs `flutter_local_notifications`), the 3-4 hour tomorrow reminder, and real launcher widgets (needs native Android code).
