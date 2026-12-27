# Blood Browser (Flutter)

**Cross-platform browser shell** built with Flutter + `webview_flutter`.

Dark UI matching the Android native version. Works on **Android**, **iOS**, and can target desktop.

> Pages currently render with the platform WebView. Upstream Blood engine is **not** integrated.

## Features (v0.2.0)

- Polished dark theme (same colors as Android shell)
- Multiple tabs with switcher
- Private mode indicator + separate tabs
- Desktop / Mobile site toggle (User-Agent)
- Find in page
- Configurable homepage + search engine (Google / DuckDuckGo / Bing / Yahoo)
- Bookmarks & History (SharedPreferences)
- Open in external browser
- Clear browsing data
- About / engine status dialog

## Quick start

```bash
git clone https://github.com/syedtayyab44/blood-browser-flutter.git
cd blood-browser-flutter
flutter create . --project-name blood_browser
flutter pub get
flutter run
```

> Note: After cloning, run `flutter create .` once to generate the platform folders (`android/`, `ios/`, etc.) if they are missing.

### Requirements

- Flutter 3.16+
- For Android: minSdk 21+ (recommended 29+)
- For iOS: iOS 12+

## Project structure

```
lib/
  main.dart          # Full browser implementation
pubspec.yaml
```

## Related

- Native Android version: [blood-browser-android](https://github.com/syedtayyab44/blood-browser-android)
- Upstream Blood Browser: [context-dot-dev/blood-browser](https://github.com/context-dot-dev/blood-browser)

## License

MIT
