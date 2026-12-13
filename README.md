# Lectern

A free, open-source desktop client for [Audiobookshelf](https://www.audiobookshelf.org/), for Windows (and Linux). It aims to be as pleasant to use as the best phone apps, on a big screen.

> Lectern is an unofficial client and isn't affiliated with or endorsed by the Audiobookshelf project.

![Lectern's home page, with Continue Listening and Recently Added](docs/home.png)

| | |
|---|---|
| ![Now Playing](docs/now-playing.png) | ![Library](docs/library.png) |
| ![Series](docs/series.png) | ![Authors](docs/authors.png) |
| ![A book's page](docs/book.png) | ![Check series: books sharing a number](docs/check-series.png) |
| ![A book page](docs/book.png) | ![Check series, a review-first tool](docs/check-series.png) |
| ![Themes](docs/appearance.png) | ![Downloads](docs/downloads.png) |

## Features

- **Home, Library, Series and Authors:** your server's shelves, a searchable cover grid, series in reading order, and author pages with photos and bios.
- **Player:** chapter list, previous and next chapter, 10 s and 30 s skip, speed from 0.75× to 3×, and a sleep timer (minutes or end of chapter). It handles books split across many files.
- **Collections and playlists:** browse the library's collections and your own playlists, and pick up at the first book you haven't finished.
- **Bookmarks:** mark a spot from the player, or press B anywhere in Lectern, name it, and jump back from the player or the book's page. They're kept on your server, so they also show in the web app and the phone apps. Bookmarks made offline are sent when the server is back.
- **Progress sync you can trust:** your position is saved every 15 seconds and whenever you pause. After a pause, sleep or lost connection, Lectern checks the server before saving again, so an old position from this PC never replaces a newer one from your phone. If another device has a different spot, Lectern asks whether to jump there or stay. Your place is also kept on your computer until the server has it, so a dropped connection or closing the app offline doesn't lose it.
- **Offline downloads:** download a book and it plays from your computer. If the server can't be reached, Lectern works offline and uploads the listening you did when the server is back, using the same rules as progress sync, so it never overwrites a spot your phone has moved past.
- **Listening stats:** today, last 7 and 30 days, all time, books finished, day streak and a 14-day chart.
- **Finished or not:** mark a book finished (with Undo), mark it not finished, or discard your progress, from the book page or by right-clicking a cover.
- **Edit and match:** fix book and author details, or match them against Audible, Google Books and other providers, one book at a time or by reviewing proposed changes for the whole library. When a title isn't found, Lectern suggests possible matches using a cleaned-up title and author. **Find missing series** looks up books that aren't in a series and suggests one; **Check series** finds missing or wrong book numbers and two books sharing a number. On the Authors page, **Tidy names** turns folder names like "Clancy, Tom - Op Center 01" into the real author (merging duplicates), and **Find all photos** offers photos and bios. On the Library page, **Find duplicates** shows books entered more than once side by side, so you can keep one copy and move your place to it. High-confidence suggestions come ticked, but nothing changes until you accept. This needs an account with edit permission (and delete permission to remove copies).
- **Windows integration:** media keys, the Quick Settings media tile and the lock screen show the book and control playback. The window remembers its size and position.
- **Every audio format, including xHE-AAC:** books that the main player can't decode, such as Audible's newer xHE-AAC files, switch automatically to Windows' own media player (Windows 11 22H2 or later).
- **Update notice:** Lectern checks GitHub once a day and tells you when a new version is out (Download, Later or Skip). You can turn it off under Appearance → About.
- **Themes:** classic light and dark themes, holiday themes (Thanksgiving, Christmas, New Year and Valentine's Day), plus bold themes inspired by pro football and hockey team colors.
- **Touch mode:** bigger controls and long-press menus for touchscreen PCs.

## Install

Download `Lectern-Setup-<version>.exe` from the [Releases](../../releases) page and run it. It installs for your Windows user only, with no admin prompt. Newer installers upgrade an existing install and keep your sign-in, settings and downloads.

**Portable version:** prefer not to install? Download `Lectern-<version>-portable.zip`, unzip it anywhere and run `Lectern\lectern.exe`. Your sign-in, settings and downloads are still kept in your Windows user profile.

Windows may warn about an unrecognised app, because releases aren't code-signed yet. Choose **More info → Run anyway**. On PCs with **Smart App Control** turned on, unsigned apps are blocked. Signing releases is planned.

## Build it yourself

You need:

- [Flutter](https://docs.flutter.dev/get-started/install/windows) (stable channel).
- Visual Studio 2022 with the **Desktop development with C++** workload.
- Windows **Developer Mode** turned on (Flutter needs it for plugins).

Then, from the project folder:

```
flutter create --platforms=windows --project-name lectern .
powershell -ExecutionPolicy Bypass -File installer\patch-windows-runner.ps1
flutter run -d windows
```

- `flutter create .` only adds missing platform files. It never overwrites the code in `lib/`.
- The patch script hooks in Lectern's own Windows code: media controls, the Windows audio player, the app ID, the Visual C++ runtime and the app's name. It's safe to run again.

**Installer:** install [Inno Setup](https://jrsoftware.org/isinfo.php) once (`winget install JRSoftware.InnoSetup`), then run:

```
powershell -ExecutionPolicy Bypass -File installer\build-installer.ps1
```

The installer is written to `installer\output\`.

**Tests:** `flutter test` runs the automated tests: progress sync (sleep, lost connection, another device further on, offline listening), Tidy names and Check series. They take a few seconds and need no server.

**Linux (for development):**

```bash
sudo apt install clang cmake ninja-build pkg-config libgtk-3-dev \
                 libmpv-dev mpv libsecret-1-dev libjsoncpp-dev
flutter create --platforms=linux --project-name lectern .
flutter run -d linux
```

### Troubleshooting

- **"Cannot open source file … cpp_client_wrapper"** after switching between `flutter run` and the installer build: run `flutter clean`, then `flutter pub get`, then build again.
- **"An Application Control policy has blocked this file":** Smart App Control is blocking the unsigned build. Turn it off on your development PC under **Windows Security → App & browser control**.

## Project layout

```
lib/
  main.dart                 app entry, providers, licences
  app_info.dart             project and tip links shown in About
  bookmarks.dart            bookmark rules and offline changes (tested in test/)
  app_log.dart              lectern.log, with sign-in tokens blanked
  theme.dart                color themes and component styling
  models.dart               data classes for API responses
  api/abs_api.dart          every Audiobookshelf API call
  sync/progress_keeper.dart the rules for saving your place (tested in test/)
  author_tidy.dart          rules for Tidy names (tested in test/)
  series_check.dart         rules for Check series (tested in test/)
  state/                    session, player (main + Windows), downloads,
                            media controls, themes, window, data folder
  screens/                  home, library, series, collections, authors,
                            book, player, downloads, stats, appearance,
                            login, dialogs
  widgets/                  covers, cards, mini player, about card
assets/supporters.txt       names thanked in About (one per line)
windows/runner/
  media_controls.cpp        Windows media keys and Quick Settings tile
  windows_player.cpp        Windows' own media player (xHE-AAC and others)
installer/                  build script, runner patch, Inno Setup script
```

## Contributing

Bug reports and pull requests are welcome. For anything big, please open an issue first so we can talk about the approach.

## Support

Lectern is free. If it's useful to you, you can leave a tip on [Ko-fi](https://ko-fi.com/K5N2297O63) or [Buy Me a Coffee](https://buymeacoffee.com/sirloin); the links are also under **Appearance → About** in the app. If you'd like your name in the app's Thank you list, say so in the note with your tip.

## License

Lectern is licensed under the [GNU General Public License v3.0](LICENSE). It bundles libmpv and FFmpeg (through media_kit) and other open-source packages. Their licences are listed in the app under **Appearance → About → Open-source licences**.

Team-color themes use original names only and aren't affiliated with or endorsed by any league or team.
