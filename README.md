# Aone

A music player that puts the songs on your phone and songs from YouTube in one library, with the same playlists, search and player. Built with Flutter.

## Getting started

You need:

- The Flutter SDK (stable channel, 3.50 or newer). Check your setup with `flutter doctor`.
- Python 3.14, which the Android build uses to add yt-dlp (YouTube) to the app. On Windows: `winget install Python.Python.3.14`. It can sit next to other Python versions.

```bash
git clone https://github.com/Kur0dono/Aone.git
cd Aone
flutter pub get
flutter run
```

## Designs

- Figma: https://www.figma.com/design/A9UexEYGqKeDAC6iZv4hM0/Untitled
- Exported screens: [docs/design/](docs/design/). There is one PNG for each screen and state, plus a few wireframes.

Match the designs closely: gradients, glows, frosted panels and corner shapes. The mini player has square corners, and the Queue is a sheet that slides up. Screen changes are instant, with no fade transitions.

## Folder structure

```
lib/
├── main.dart              # Entry point, only runs the app
├── app/                   # App setup: MaterialApp, theme, navigation
├── core/                  # Shared by every feature
│   ├── constants/         # Fixed values (sizes, durations, strings)
│   ├── theme/             # Colors, text styles, gradients from Figma
│   ├── utils/             # Small helper functions
│   └── widgets/           # Reusable widgets (song tile, buttons, cards)
├── data/                  # Shared data layer
│   ├── models/            # Song, Playlist, ...
│   ├── repositories/      # Read and write app data (database, files)
│   └── services/          # Audio playback, YouTube, phone storage, downloads
└── features/              # One folder per area of the app
    ├── onboarding/        # Welcome, feature intro pages, name setup, storage access
    ├── home/              # Home tab: recently played, jump back in, most listened
    ├── search/            # Search tab: search by song name or YouTube link
    ├── library/           # Library tab: All, Playlists, Downloaded, On my phone
    ├── playlist/          # Playlist page, new playlist, edit details, add songs
    ├── player/            # Now Playing, mini player, Queue
    └── settings/          # Streaming and download quality, cache, name

assets/
├── images/                # Images used in the app
├── icons/                 # Custom icons
└── fonts/                 # Custom fonts (add them to pubspec.yaml)

docs/design/               # Design PNGs exported from Figma
test/                      # Tests
```

Inside each feature folder:

- `screens/` holds full pages, one widget per file (for example `home_screen.dart`).
- `widgets/` holds smaller pieces used only by that feature.
- `providers/` holds that feature's state, written with [Riverpod](https://riverpod.dev) (`flutter_riverpod`). The whole app is wrapped in a `ProviderScope` in `main.dart`.

If a widget is used by more than one feature, move it to `core/widgets/`. If a model or service is used by more than one feature, move it to `data/`.

Empty folders contain a `.gitkeep` file so git keeps them. Delete it once the folder has real files.

## Naming

- Files and folders: `snake_case.dart`
- Classes and widgets: `PascalCase`
- Variables and functions: `camelCase`
