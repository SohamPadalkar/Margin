# Margin

**One page at a time.**

Margin is an offline reader for Android. Bring your own books and comics, pick up where you left off, and build a reading habit with a daily goal and streaks.

## Download the 1.1.0 beta

Get the APK from [GitHub Releases](../../releases).

| Platform | File | Install |
| --- | --- | --- |
| Android (ARM64) | `Margin-1.1.0-Android-arm64.apk` | Download and open the APK. Android may prompt you to allow installs from the app that opened it. |

## Reading in Margin

- Open **Library**, tap **+**, and choose a local EPUB or CBZ. Android also supports PDF reading.
- Use **Continue reading** to return to your saved position, even offline.
- Select EPUB text to highlight it, save a quote, or add a note. Open **Saved Passages** to revisit it.
- Swipe through CBZ comics and zoom into individual panels. On Android, Margin hides the status bar while you read.
- Choose **Paper**, **Dusk**, or **Midnight**, adjust text size and line spacing, and see your reading time, goal, and streak in **Activity**.

Your books, progress, and Saved Passages are stored on the device you read on.

## Screenshots

| Continue reading | Library | Reading activity |
| :---: | :---: | :---: |
| <img src="docs/screenshots/home.jpg" alt="Margin Home with Continue reading and the daily goal" width="220"> | <img src="docs/screenshots/library.jpg" alt="Margin Library with imported books and progress" width="220"> | <img src="docs/screenshots/activity.jpg" alt="Reading activity with time, streaks, and history" width="220"> |

| Paper | Dusk | Midnight |
| :---: | :---: | :---: |
| <img src="docs/screenshots/paper.jpg" alt="Paper theme with a warm off-white background" width="220"> | <img src="docs/screenshots/dusk.jpg" alt="Dusk theme with a soft charcoal background" width="220"> | <img src="docs/screenshots/midnight.jpg" alt="Midnight theme with a black background" width="220"> |

The screenshots are from a development build.

## Run from source

Margin is built with Flutter, Riverpod, and Drift. Set up Flutter for Android or Windows using the [Flutter installation guide](https://docs.flutter.dev/install), then run these commands from the repository root.

```powershell
flutter pub get
flutter analyze
flutter test
```

Use `flutter run -d windows` for Windows. For Android, connect a device with USB debugging enabled, run `flutter devices`, and pass the Android device ID to `flutter run -d`.

## Feedback

For a bug report, include your device, OS version, Margin version, steps to reproduce, and the file format if relevant. [Open an issue](../../issues/new).

