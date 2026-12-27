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
flutter build apk --release --no-shrink
```

Add a repository Actions secret named `TMDB_API_KEY` and run the **Sync TMDB
catalog** workflow to populate the bundled and GitHub-hosted metadata cache.
The workflow refreshes it every six hours and commits to `ana`; GitHub scheduled
workflows must also exist on the repository's default branch. The initial
bundled cache contains only the demo streams, so TMDB categories remain empty
until the first successful sync. The app does not need a TMDB key at runtime.

The TV/desktop connection screen is informational: this repository has no
pairing or synchronization backend, and saved items remain on the device.
The workflow also configures the generated Android project with shrinking
disabled and enables `FLAG_SECURE`. Locally generated Android projects do not
include those workflow-specific settings.
