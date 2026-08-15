# LocalLink (mobile)

Flutter mobile app for **LocalLink** - a local marketplace on the map:
jobs, services, and products near you, with chat and deals.

Website: https://locallinkapp.co

## Stack

- Flutter (iOS + Android)
- BLoC / Cubit
- Google Maps + Yandex MapKit
- Firebase Messaging (push)
- Dio + WebSocket chat

## Features

- Map with nearby jobs / services / market listings
- Create and manage listings
- In-app chat (text, photos, voice, files)
- Auth by phone OTP (+ Google / Apple sign-in where configured)
- Profile, favorites, notifications
- Account deletion flow

## Setup

1. Install Flutter SDK (stable)
2. Copy config:
   ```bash
   cp dart_defines.example.json dart_defines.development.json
   ```
   Fill API keys and your backend URL.
3. Android maps keys also go to `android/gradle.properties`
4. iOS maps keys: `ios/Runner/Info.plist` (`GMSApiKey`, `YandexMapKitApiKey`)
5. Firebase: run `flutterfire configure` or fill `lib/firebase_options.dart`
6. Install deps and run:
   ```bash
   flutter pub get
   flutter run --dart-define-from-file=dart_defines.development.json
   ```

### Release build

```bash
flutter build appbundle --release --dart-define-from-file=dart_defines.production.json
flutter build ipa --release --dart-define-from-file=dart_defines.production.json
```

Android signing: copy `android/key.properties.example` to `android/key.properties` and add your keystore (not committed).

## Project structure

```
lib/
  app/           # router, DI, theme
  core/          # network, constants, utils
  features/      # auth, map, jobs, market, services, chat, profile, ...
  l10n/          # EN / RU / UZ
android/ ios/    # platform projects
assets/          # icons, images, pins
```

## Notes for reviewers

- Backend API is separate (Laravel). Point `API_BASE_URL` to a running server.
- Secrets are not included in this repo. Use `dart_defines.example.json`.
- Production app is available / submitted via Google Play and App Store under LocalLink.

## License

Proprietary. Source shared for startup competition review only.
