# Infinity TV

Infinity TV is a Flutter media demo app built with `media_kit`. The catalog uses
legal, open-source demo streams and does not ship pirated or unauthorized
playlists.

Features include Prime demo subscription status, AdMob banners, a media player,
quality and playback controls, spoiler comments, likes, and email reporting.

TMDB metadata and official trailer references are refreshed by the scheduled
catalog workflow using the `TMDB_API_KEY` GitHub Actions secret. The app reads
the published catalog from GitHub and falls back to the bundled copy when it
is unavailable. Run the workflow once to populate the catalog after setup.
GitHub requires the workflow file on the repository's default branch for
scheduled and manual runs; it checks out and updates `ana`.
The bundled TMDB snapshot starts empty, so metadata and trailers are unavailable
offline until a populated snapshot is included in a subsequent app build.
The existing public-domain catalog remains separate; verified broadcaster
full episodes have not yet been added.

The TV and desktop pairing screen is a local demonstration: its code, QR and
status are stored on the current device and do not connect or synchronize
devices.

Long-press the Infinity TV/version row in Settings to open the local admin
panel. The initial PIN is `1453`; change it in the panel. Added media and
announcements are stored only on that device and are not shared or synced.
The PIN is a convenience gate, not protection against someone with access to
the app's local storage. Clearing app data removes the PIN and local content.
Only add streams you are authorized to distribute or view.

## Build

```sh
flutter create --platforms=android .
flutter pub get
flutter test
flutter build apk --release --no-shrink
```

For catalog updates, add a repository Actions secret named `TMDB_API_KEY`;
the API key is not needed in the app build. The APK workflow configures the
generated Android project with shrinking
disabled and enables `FLAG_SECURE`. Locally generated Android projects do not
include those workflow-specific settings.
