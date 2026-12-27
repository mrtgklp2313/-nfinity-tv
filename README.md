# Infinity TV

Infinity TV is a Flutter media demo app built with `media_kit`. The catalog uses
legal, open-source demo streams and does not ship pirated or unauthorized
playlists.

Features include Prime demo subscription status, AdMob banners, a media player,
quality and playback controls, spoiler comments, likes, and email reporting.

## Build

```sh
flutter create --platforms=android .
flutter pub get
flutter test
flutter build apk --release --no-shrink --dart-define=TMDB_API_KEY=YOUR_TMDB_API_KEY
```

TMDB API credentials are injected at build time and are not committed in the
source. For GitHub Actions, add a repository Actions secret named
`TMDB_API_KEY`; the APK workflow passes it to Flutter using `--dart-define`.
The workflow also configures the generated Android project with shrinking
disabled and enables `FLAG_SECURE`. Locally generated Android projects do not
include those workflow-specific settings.
