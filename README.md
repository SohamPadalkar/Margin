
<div align="center">

<img src="docs/branding/github_banner.png" alt="Margin — One page at a time." width="100%">

<br>

**Less scrolling. More reading.**

A thoughtfully designed, offline-first reading app built to make reading a part of everyday life.

[![Release](https://img.shields.io/badge/release-v1.1.0_beta-858F78?style=flat-square)](../../releases)
![Platform](https://img.shields.io/badge/platform-Android-262923?style=flat-square)
![Flutter](https://img.shields.io/badge/built_with-Flutter-02569B?style=flat-square&logo=flutter)
![Offline](https://img.shields.io/badge/offline-first-858F78?style=flat-square)

[**Download Margin**](../../releases) · [Features](#features) · [Screenshots](#a-closer-look) · [Roadmap](#roadmap)

</div>

---

## Why Margin?

Our phones have become devices we instinctively reach for whenever we have a moment to spare. More often than not, that moment turns into endless scrolling.

Margin started with a simple question:

**What if reading was as effortless as opening a social media app?**

Margin is a personal reading space designed around simplicity, intentionality, and the joy of reading. Bring your own books, make yourself comfortable, and build a reading habit — one page at a time.

No unnecessary distractions. No account required.

Just you and your books.

## Download

Margin is currently available as an Android public beta.

| Platform | Version | Availability |
| :--- | :--- | :--- |
| Android (ARM64) | v1.1.0 Beta | [Download APK](../../releases) |
| Windows | In development | Planned |
| iOS | Not available | Future consideration |

### Installation

1. Visit the [GitHub Releases](../../releases) page.
2. Download `Margin-1.1.0-Android-arm64.apk`.
3. Open the downloaded APK.
4. Allow installation from your browser or file manager if prompted.
5. Open Margin and import your first book.

## A closer look

<div align="center">

<table>
<tr>
<td align="center"><b>Home</b></td>
<td align="center"><b>Library</b></td>
<td align="center"><b>Activity</b></td>
</tr>
<tr>
<td><img src="docs/screenshots/home.jpg" width="240" alt="Margin Home"></td>
<td><img src="docs/screenshots/library.jpg" width="240" alt="Personal Library"></td>
<td><img src="docs/screenshots/activity.jpg" width="240" alt="Reading Activity"></td>
</tr>
<tr>
<td align="center">Pick up where you left off.</td>
<td align="center">Your books, your space.</td>
<td align="center">Build a reading habit.</td>
</tr>
</table>

</div>

### A reading experience that feels like yours

Choose an appearance that suits your environment, your mood, and your reading preferences.

<div align="center">

<table>
<tr>
<td align="center"><b>Paper</b></td>
<td align="center"><b>Dusk</b></td>
<td align="center"><b>Midnight</b></td>
</tr>
<tr>
<td><img src="docs/screenshots/paper.jpg" width="240" alt="Paper reading theme"></td>
<td><img src="docs/screenshots/dusk.jpg" width="240" alt="Dusk reading theme"></td>
<td><img src="docs/screenshots/midnight.jpg" width="240" alt="Midnight reading theme"></td>
</tr>
<tr>
<td align="center">Inspired by physical books.</td>
<td align="center">Soft, comfortable darkness.</td>
<td align="center">Minimal, immersive darkness.</td>
</tr>
</table>

</div>

<sub>Screenshots captured from a development build. Minor visual differences may exist in the released version.</sub>

## Features

### Your personal library

- Import and organize your own books.
- Support for EPUB, PDF, and CBZ files on Android.
- Automatically saved reading progress.
- Continue reading from where you left off.

### Designed for reading

- Three carefully designed reading themes.
- Adjustable text size and line spacing.
- Distraction-free, immersive reading.
- PDF reading and experimental intelligent text reflow.
- Comic book reading with swipe navigation and zoom.

### Keep what matters

- Highlight meaningful EPUB passages.
- Save your favourite quotes.
- Add personal notes.
- Revisit everything through Saved Passages.

### Build a reading habit

- Track daily reading time.
- Set personal reading goals.
- Maintain reading streaks.
- Explore your reading activity and history.

### Offline by design

- No account required.
- Read without an internet connection.
- Books, reading progress, notes, and highlights are stored locally.
- Your reading space belongs to you.

## Supported formats

| Format | Support |
| :--- | :--- |
| EPUB | Customizable text reading, highlights and notes |
| PDF | Native document reading and experimental text reflow |
| CBZ | Comic reading, swipe navigation and zoom |

## Built with

| Technology | Purpose |
| :--- | :--- |
| Flutter | Cross-platform application framework |
| Dart | Application development |
| Riverpod | Reactive state management |
| Drift | Local database and persistence |
| SQLite | Offline data storage |
| Kotlin | Native Android integrations |
| SharedPreferences | Persistent application preferences |

## Getting started with development

### Prerequisites

- Flutter SDK
- Android SDK and Android Studio
- Git
- An Android device or emulator

Follow the [Flutter installation guide](https://docs.flutter.dev/install) to configure your development environment.

### Run locally

```bash
git clone https://github.com/SohamPadalkar/Margin.git
cd Margin

flutter pub get
flutter analyze
flutter test
flutter run
```

### Build for Android

```bash
flutter build apk --release --target-platform android-arm64
```

A signed release build requires your own Android signing configuration. Private signing credentials are intentionally excluded from this repository.

## Roadmap

### Available in v1.1.0 Beta

- [x] Personal book library
- [x] EPUB reading
- [x] PDF reading
- [x] CBZ comic reading
- [x] Reading progress persistence
- [x] Paper, Dusk, and Midnight themes
- [x] Highlights, quotes, and notes
- [x] Reading goals and streaks
- [x] Immersive reading
- [x] Offline-first architecture

### Looking ahead

- [ ] Improved intelligent PDF reflow
- [ ] More accurate chapter and heading detection
- [ ] Expanded reading customization
- [ ] Improved reading analytics
- [ ] Windows desktop release
- [ ] Optional cross-device synchronization
- [ ] Reading challenges and social features
- [ ] iOS support exploration

## Beta notes

Margin is under active development. Some features are still evolving.

- PDF text reflow and chapter detection may vary depending on the document.
- Native splash appearance may not always match the selected reading theme.
- The current public APK targets ARM64 Android devices.
- Reading data is currently device-local.

## Feedback

Found a bug or have an idea that could make Margin better?

[Open an issue](../../issues/new) and include your device, operating system, application version, and relevant details.

Feedback from real readers will help shape the future of Margin.

## Developer

Designed and developed by **Soham Padalkar**.

[GitHub](https://github.com/SohamPadalkar)

---

<div align="center">

<img src="assets/branding/app_icon.png" width="72" alt="Margin logo">

### margin.

*One page at a time.*

Made for people who want to read more.

If Margin helps you build a reading habit, consider giving the repository a star.

</div>
