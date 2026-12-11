**English** | [日本語](README.ja.md)

# CD Player

A tiny menu bar app for playing audio CDs on macOS.

![CD Player](docs/screenshot.png)

## Features

- **Menu bar only.** No Dock icon and no window. Everything lives in a small panel under the menu bar item.
- **Detects audio CDs automatically.** Insert a disc and the tracks appear. Eject it and the app goes back to waiting.
- **Shows the time in the menu bar.** `▶ 1:23` while playing, `❚❚ 1:23` while paused, and a disc icon when stopped.
- **Liquid Glass panel.** Shows the track title, disc name, seek bar, previous / play-pause / next, volume, a track list, and eject.
- **Captures the keyboard media keys.** While a CD is loaded, ⏯ ⏭ ⏮ control CD Player instead of launching Music.app. When there is no disc, the keys go to Spotify or Music as usual.
- **Sound effects.** A soft two-note chime when you play or pause.
- **Now Playing.** Shows up in Control Center and responds to headphone controls.

### Controls

| Action | How |
| --- | --- |
| Open the panel | Click the menu bar item |
| Open the menu | Right-click (or Control-click) the menu bar item |
| Play / pause | Play button, Space (panel open), or ⏯ |
| Previous / next track | Buttons, ← / → (panel open), or ⏮ / ⏭ |
| Play a specific track | Open the track list (list icon) and click a track |
| Quit | ⌘Q, or **Quit CD Player** in the right-click menu |

The right-click menu has two toggles:

- **Sound Effects**: turns the play/pause chime on or off.
- **Capture Media Keys**: when on (the default), the keyboard media keys control CD Player while a CD is loaded. Turn it off if you want the keys to control another app, such as Spotify, while a CD is inserted.

## Requirements

- macOS 13 Ventura or later. The Liquid Glass look needs macOS 26 or later. Earlier versions use a frosted material instead. So far it has only been tested on the latest macOS.
- An optical drive that can read audio CDs, built in or external (for example Apple USB SuperDrive).

## Install

### Download

CD Player is free. Download `CDPlayer-<version>.zip` from [Releases](https://github.com/nakagaw/cd-player/releases). It runs on both Apple silicon and Intel Macs.

The app is not notarized by Apple, so macOS blocks it the first time you open it. To open it:

1. Unzip the download and move **CDPlayer.app** to your Applications folder.
2. Open it. macOS shows a warning that it cannot verify the developer. Click **Done**.
3. Open **System Settings > Privacy & Security**, scroll down, and click **Open Anyway** next to the message about CDPlayer.
4. Open the app again and confirm.

You only need to do this once. If you prefer the Terminal, this removes the quarantine flag instead of steps 2–4:

```bash
xattr -dr com.apple.quarantine /Applications/CDPlayer.app
```

When you install a newer version, you may need to allow Accessibility again (see below).

### Allow Accessibility (for the media keys)

To use the ⏯ ⏭ ⏮ keys before macOS hands them to Music.app, CD Player needs Accessibility permission.

1. Insert a CD. macOS asks for permission the first time.
2. Turn on **CD Player** in **System Settings > Privacy & Security > Accessibility**. The panel also shows an **Open** button that takes you there.
3. That's it. No restart is needed, and the app picks up the permission within a few seconds.

CD Player only looks at the media key events (play, next, previous). It does not read any other keys. If you don't want to give this permission, turn off **Capture Media Keys**. The panel and Now Playing controls still work without it.

## Build from source

You need Swift 5.9 or later. Install Xcode or the Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/<your-name>/cd-player.git
cd cd-player
./build-app.sh
open build/CDPlayer.app
```

`build-app.sh` builds a release binary with SwiftPM and packages it as `build/CDPlayer.app`. It also generates the app icon (`.icns`) from `Assets/AppIcon.png` and copies in the Lucide icons.

`Assets/AppIcon.png` itself is drawn by `scripts/make-icon.swift`. To redraw it:

```bash
swift scripts/make-icon.swift
```

### Signing

macOS ties the Accessibility permission to the app's code signature. If the signature changes with every build, you have to grant the permission again after each rebuild. The script picks a signing identity in this order:

1. The `CODESIGN_IDENTITY` environment variable, if set
2. The first **Apple Development** or **Developer ID Application** certificate in your keychain
3. Ad-hoc signing (`-`) if no certificate is found

```bash
CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" ./build-app.sh
```

### Bundle ID

The bundle ID identifies the app to macOS. macOS uses it to store the app's settings and to remember permissions such as Accessibility. It is set at the top of `build-app.sh` (`BUNDLE_ID`, default `com.heyyo.cdplayer`). If you build your own fork, you can override it:

```bash
BUNDLE_ID=io.github.your-name.cdplayer ./build-app.sh
```

If you change the bundle ID, macOS treats the app as a different app, so you need to grant Accessibility again.

### Release zip

```bash
./scripts/make-release.sh
```

This builds a universal (Apple silicon + Intel) app with ad-hoc signing, so no personal certificate is embedded, and writes `dist/CDPlayer-<version>.zip`. Upload the zip to a GitHub release. The version is set at the top of `build-app.sh`.

## How it works

- **Audio CDs as files.** macOS mounts an audio CD at `/Volumes/<disc name>/`, with each track as a virtual AIFF file (`1 Audio Track.aiff`, ...) plus a hidden `.TOC.plist`. CD Player finds that volume and plays the tracks with `AVAudioPlayer`. Mount and unmount notifications from `NSWorkspace` keep the track list in sync.
- **Media keys.** A `CGEventTap` watches for system-defined media key events. While a CD is loaded and capture is on, it handles ⏯ ⏭ ⏮ itself and swallows the events, so macOS does not launch Music.app. In all other cases the events pass through unchanged.
- **Now Playing.** `MPNowPlayingInfoCenter` and `MPRemoteCommandCenter` publish the current track and accept commands from Control Center and headphones.
- **Menu bar label.** The `▶ 1:23` label is drawn as one template image, so the icon and digits stay aligned and adapt to light and dark menu bars.
- **Sound effects.** The chime is synthesized in code and played on a separate `AVAudioEngine`, so it never interrupts the CD audio.

### Project layout

```
Sources/CDPlayer/
  CDPlayerApp.swift          App entry point and AppDelegate
  CDPlayerModel.swift        Disc detection and playback
  StatusBarController.swift  Menu bar item, panel (popover), right-click menu
  MenuBarView.swift          Panel UI (SwiftUI)
  MenuBarLabelImage.swift    "▶ 1:23" menu bar image
  MediaKeyTap.swift          Media key capture (CGEventTap)
  NowPlaying.swift           Now Playing info and remote commands
  SoundEffects.swift         Synthesized play/pause chime
  Lucide.swift               Lucide icon loader and glass helpers
Assets/
  AppIcon.png                App icon (generated by scripts/make-icon.swift)
  Icons/                     Lucide SVG icons and license
scripts/
  make-icon.swift            Draws the app icon
  make-release.sh            Builds the release zip
build-app.sh                 Build and package script
```

## Credits

- Icons: [Lucide](https://lucide.dev), ISC License. See `Assets/Icons/LICENSE-lucide.txt`.
- App icon: original, drawn in code by `scripts/make-icon.swift`.

## License

[MIT](LICENSE)
