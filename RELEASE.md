# Prepare a Rummy Tracker Google Play release

Use this workflow when asked to bump the version, prepare a bundle, or cut an
Android release. Example: **“Bump the version and create a bundle. What's new:
Google Play updates with an animated update card.”** Complete the version bump,
signed bundle, verification, release title, and release notes in the same task.

Latest prepared release: **3.2.0 (code 3)** — Google Play updates with an animated
update card. See [the release record](output/google-play/Rummy-Tracker-3.2.0-3.md).

## Choose the changes and version

1. Use the changes supplied by the user. Otherwise review the working tree and
   history against the last release record in `output/google-play/`, release tag,
   or previous version bump. Include existing uncommitted app changes in the build;
   preserve unrelated work. Describe only changes actually included.
2. Read `rummy_tracker/pubspec.yaml` and previous exported bundles/records.
   Increment patch for fixes and refinements, minor for a new feature, and major
   for a breaking change. Follow an explicitly requested version instead.
3. Set `version: X.Y.Z+N` in `rummy_tracker/pubspec.yaml`. Choose `N` above the
   highest known code in source, exported bundles, and any Play Console
   information supplied by the user. Never reuse an uploaded code. Reuse an
   assigned version when retrying the same unfinished release. If Play Console
   cannot be checked, report that the code is based on local history and must be
   checked before upload.
4. Update the README version. Keep Android package `com.rummy.tracker` and the
   existing release upload key. Never print signing passwords or copy keys into
   release files. Credits already use `PackageInfo.fromPlatform()`; do not
   hardcode a version in the interface.

## Validate and build

Run from `rummy_tracker` with the installed Flutter SDK and a compatible JDK:

```powershell
flutter pub get
flutter test --no-pub
flutter analyze --no-pub --no-fatal-infos
flutter build appbundle --release --no-pub
python tool/verify_play_release.py
```

Inspect each exit code before continuing. Fix failures introduced by the release
changes. Report any remaining analyzer notices. The existing updater, storage,
and installed-version tests must pass. Do not substitute an older AAB after a
failed build.

`tool/verify_play_release.py` checks the fresh bundle against `pubspec.yaml`,
validates it with official bundletool, verifies its release signature and pinned
upload certificate, and checks 16 KB native-library alignment. It uses the
existing `output/play-release/bundletool-all-1.18.3.jar`; set `BUNDLETOOL_JAR` to
another official bundletool JAR when needed. Java tools are found through
`JAVA_HOME`, PATH, or Android Studio's bundled JDK on this Windows machine.

The Android build uses Gradle 9.3.1, AGP 9.1.1 and Java 17. Keep Flutter's legacy
Kotlin/DSL compatibility flags while installed Flutter plugins require them.
If a later SDK needs another migration, make the smallest compatible change and
verify a real release build; do not bypass dependency validation to claim success.
See [Flutter's migration guide](https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers).

## Export and record

Only after the build and verification succeed:

1. Copy `rummy_tracker/build/app/outputs/bundle/release/app-release.aab` to
   `output/google-play/Rummy-Tracker-X.Y.Z-N.aab`. Preserve previous releases;
   never overwrite an export with different contents under the same version.
2. Save `release-notes-X.Y.Z-N.txt` beside it with the tagged Play Console notes.
3. Save `Rummy-Tracker-X.Y.Z-N.md` beside it with the release title, version/code,
   preparation date, source commit and uncommitted-change status, included
   changes, bundle size/SHA-256, checks performed, and delivery limitations.
   Confirm the copied bundle's hash matches the verified original.
4. Open Explorer with the exported AAB selected:

   ```powershell
   explorer.exe /select,"ABSOLUTE_BUNDLE_PATH"
   ```

## Title and release notes

Use a descriptive title followed by the version: `<Main change> - X.Y.Z`.
Follow a supplied title, otherwise choose one from the actual changes. Give the
title in its own copyable block; do not call every release “What's New”.

Follow the user's Play Console locale template when supplied. Otherwise retain
the user's preferred order: `en-US`, `hr`, `sr`. Use English, Croatian,
and Serbian Latin respectively; omit German. These translations do not mean new
interface languages were added; the app supports English and Bosnian.

Put all localized descriptions in **one** copyable block, with each tag on its
own line. Keep each language's text within 500 Unicode characters including
spaces and line breaks. Describe user-visible behavior, main change first.

```text
<en-US>
- Main change in English.
</en-US>
<hr>
- Glavna promjena na hrvatskom.
</hr>
<sr>
- Glavna promena na srpskom.
</sr>
```

In the final reply, link this workflow, the exported AAB, and the release record.
State the version/code, give the title and tagged notes, and briefly report
validation and any remaining limitation. If blocked, identify the exact blocker
and the deliverables that are ready.

## Google Play delivery

Preparation creates local files. Uploading or rolling out requires a separate
instruction. Do not claim a publication or device test that was not performed.

Each uploaded release needs a higher version code and the existing package/signing
identity. Ordinary version bumps need no updater code changes or preference
resets. The prompt cooldown is 24 hours per offered code. Updates download with
Play consent; installation waits for Restart and successful local score saves.
Checks and the animated card appear at the main menu, outside games and dialogs.

This first updater-enabled release enables subsequent in-app updates; older
builds without this code cannot show the card. Verify delivery using an older
updater-enabled Play-installed build and an eligible higher-code release, or
follow [Google's internal app sharing test](https://developer.android.com/guide/playcore/in-app-updates/test).
Record both codes, distribution path, score retention, and results. Mocked tests
and sideloaded debug builds do not prove Play availability. Draft uploads alone
do not publish an update; verify the intended track, rollout, and account/device
eligibility. See [Play's release instructions](https://support.google.com/googleplay/android-developer/answer/9859348?hl=en).
