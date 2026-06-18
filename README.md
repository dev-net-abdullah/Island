# Island

A native macOS Dynamic Island-style music pill — smooth expand/collapse animations, now-playing info, and transport controls for **Apple Music** and **Spotify**.

Optimized for Macs **without a notch** (e.g. MacBook Air M1): the pill floats centered below the menu bar. Notch Macs are also supported.

## Features

- Collapsed pill with album art and transport controls
- Hover to expand into a card with artwork, title, artist, and scrubber
- Scrubbable progress bar with a draggable thumb
- Previous / play-pause / next
- Smooth progress interpolation between polls
- Album-art accent color and optional blurred background
- **Audio waves** — Siri-style animated bars when a track is playing (collapsed pill)
- **System notifications** — incoming alerts appear as a separate orb beside the island (music keeps playing); hover the orb for a preview
- **Liquid Glass** styling on macOS Tahoe (26+), with material fallback on older releases
- Menu-bar settings (theme, pill size, launch at login)
- No Dock icon — runs as a background agent app

## Requirements

- macOS 14 Sonoma or later (liquid glass requires macOS 26 Tahoe)
- Swift 6 toolchain (`xcode-select --install` if needed)
- Apple Music and/or Spotify for playback

## Build & Run

```bash
./scripts/build_app.sh --run
```

This compiles a release build, packages `build/Island.app`, and launches it.

Other commands:

```bash
swift build -c release      # compile only
./scripts/build_app.sh      # build .app without launching
```

**First launch:** Because the app is ad-hoc signed, you may need to right-click `build/Island.app` → **Open**, or allow it under System Settings → Privacy & Security.

## App icon

Logo assets live in `Resources/` (`AppIcon.png`, `MenuBarIcon.png`). Rebuild to refresh the app bundle:

```bash
./scripts/build_app.sh --run
```

The ♪ menu bar uses your logo; Finder and System Settings use `AppIcon.icns`.

## Permissions

Island controls music apps via AppleScript. macOS will prompt once per app:

**System Settings → Privacy & Security → Automation**

Enable Island for **Music** and/or **Spotify**.

### System notifications in the island

To mirror incoming macOS notifications beside the music pill (iOS Dynamic Island style), enable **♪ → System Notifications**. A circular orb with the app icon appears next to the island — hover it for a preview. Music playback is unaffected.

macOS protects the Notification Center database, so Island needs **Full Disk Access**:

1. **System Settings → Privacy & Security → Full Disk Access**
2. Add **`build/Island.app`** (not Terminal)
3. **Quit and reopen Island** after granting access
4. Enable **♪ → System Notifications**

The menu will show **"System Notifications (Needs FDA)"** if access is still blocked.

Only notifications that arrive **after** you enable the feature are shown.

## Usage

1. Start playing music in Apple Music or Spotify.
2. Hover the pill at the top center of your screen to expand it.
3. Use the transport buttons or drag the progress bar to seek.
4. Click the **♪** menu-bar icon for settings.

### Settings

| Option | Description |
|--------|-------------|
| Theme from Artwork | Tint controls and progress bar from album art |
| Blurred Artwork Background | Show blurred cover inside the expanded card |
| Hide When Idle | Hide the pill when nothing is playing |
| Audio Waves | Animated sound bars on the collapsed pill while playing |
| System Notifications | Show incoming macOS notifications in the island |
| Pill Size | Compact / Default / Large |
| Launch at Login | Start Island when you log in |

## Project Structure

```
Sources/Island/
  IslandApp.swift           App entry point
  AppDelegate.swift         Lifecycle
  AppSettings.swift         User preferences
  MenuBar/                  Menu-bar status item
  Media/                    AppleScript music sources
  Island/                   Overlay UI + panel controller
scripts/build_app.sh        Build & package script
```

## Tech Notes

- **UI:** SwiftUI inside a borderless `NSPanel` at status-bar level
- **Glass:** Native `glassEffect(.regular.interactive())` with `GlassEffectContainer` + morphing on macOS 26+
- **Music:** AppleScript to Music.app and Spotify.app (no private APIs)
- **Polling:** 1-second refresh with local progress interpolation for smooth UI

## Roadmap (v2)

- System-wide now playing via MediaRemote adapter
- YouTube Music support
- Swipe gestures for track skip

## License

MIT
