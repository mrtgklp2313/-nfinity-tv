# Infinity TV

Infinity TV is a Flutter media demo app built with `media_kit`. The catalog uses
legal, open-source demo streams and does not ship pirated or unauthorized
playlists.

Features include Prime demo subscription status, AdMob banners, a media player,
quality and playback controls, spoiler comments, likes, and email reporting.

TMDB metadata and official trailer references are refreshed by the scheduled
catalog workflow using the `TMDB_API_KEY` GitHub Actions secret. The app reads
the published catalog from GitHub and falls back to the bundled copy when it
is unavailable. The separate public-domain catalog keeps the last valid
remote download on the device and uses its bundled snapshot if no cached copy
is available. Run the workflow to refresh the TMDB catalog after setup.
Search covers movies and series in this cached catalog, not the full TMDB database.
The home showcase combines popular and top-rated Turkish films, popular Turkish
series, and Turkish theatrical releases. TMDB entries link to official trailers
when available; full-length streams remain in the separate `remote/catalog.json`.
GitHub requires the workflow file on the repository's default branch for
scheduled and manual runs; it checks out and updates `ana`.
The bundled snapshot includes Blender open films and official YouTube trailers
as a fallback. Playback and thumbnails still require an internet connection.

The TV and desktop pairing screen is a local demonstration: its code, QR and
status are stored on the current device and do not connect or synchronize
devices.

Long-press the Infinity TV/version row in Settings to open the local admin
panel. The initial PIN is `1453`; change it in the panel. Added media and
announcements are stored only on that device and are not shared automatically.
Use the panel's catalog export to copy JSON and commit it to
`remote/catalog.json` on `ana` to publish changes. When exporting offline,
check that the bundled source is current before replacing the remote file,
so newer published content is not accidentally lost.
The PIN is a convenience gate, not protection against someone with access to
the app's local storage. Clearing app data removes the PIN and local content.
Only add streams you are authorized to distribute or view.

## Build

```sh
flutter create --platforms=android .
flutter pub get
flutter analyze
flutter test
flutter build apk --release --no-shrink
```

For catalog updates, add a repository Actions secret named `TMDB_API_KEY`;
the API key is not needed in the app build. The APK workflow configures the
generated Android project with shrinking
disabled and enables `FLAG_SECURE`. Locally generated Android projects do not
include those workflow-specific settings.

The App Bundle workflow runs on pushes to `ana` and can also be started
manually. Configure all four repository Actions secrets `KEYSTORE_BASE64`
(base64-encoded upload keystore), `KEYSTORE_PASSWORD`, `KEY_ALIAS`, and
`KEY_PASSWORD` to sign `infinity-tv-aab` with the upload key. Without all four,
the bundle uses the debug key and is **not suitable for Google Play**. Keep the
upload key safe and use the same key for future updates. The application ID is
`com.infinitytv.app`; the version name and code come from `pubspec.yaml`.
Increment the build number after `+` for each Play upload.

Configure GitHub Pages to publish the `docs/` folder on `ana` before using
`https://mrtgklp2313.github.io/-nfinity-tv/privacy-policy.html` in Play Console.
The app's current feedback address (`destek@infinitytv.example`) is a
placeholder, not a working mailbox: replace it in the app and policy with a
real support address before publication. Review the policy, data-safety
disclosures, and the workflow's AdMob test app ID for the production release.
