# BubbleMac

**[Download BubbleMac 1.2 for macOS (ZIP, 1.94 MB)](https://github.com/sittipas/BubbleMac/releases/download/v1.2/BubbleMac-1.2-universal.zip)** · [Release notes and SHA-256](https://github.com/sittipas/BubbleMac/releases/tag/v1.2)

Apple silicon and Intel · macOS 12 Monterey or later · No Xcode required

Remember leaving your Windows 7 desktop alone just long enough for the **Bubbles** screensaver to kick in? BubbleMac brings that little bit of nostalgia to macOS. Iridescent bubbles drift over your open windows, bounce off one another and pop in a wave from your pointer when you come back.

<p align="center">
  <img src="docs/pop.gif" width="680" alt="Bubbles drift across a dark background, then burst into tiny rainbow droplets in a wave from the center.">
</p>

BubbleMac is a native Swift menu bar app. It runs locally with no third-party dependencies. There's also a separate screen saver for people who prefer a dark background.

[Install](#install) · [Build from source](#build-and-run) · [Controls](#controls) · [Screenshots](#screenshots) · [Troubleshooting](#troubleshooting)

## Install

1. Unzip `BubbleMac-1.2-universal.zip` and drag **BubbleMac.app** into **Applications**.
2. Open BubbleMac and choose **Show Bubbles Now**. Move the pointer to pop the bubbles.
3. Click the two-bubble icon in the menu bar to set the idle delay. The default is two minutes.

**First launch** — The app is signed locally (ad hoc) and has not been notarized by Apple. If macOS blocks it, review [Apple’s guidance on opening downloaded apps](https://support.apple.com/en-us/102445) or build it from source below.

The ZIP contains the menu bar app. To get the optional `BubbleMac.saver` bundle, use the source build.

## Build and run

You'll need a Mac with **Swift 6** and the macOS SDK. Run `swiftc --version` in Terminal to check. If the developer tools are missing, run `xcode-select --install` and finish the installation first.

```sh
git clone https://github.com/sittipas/BubbleMac.git
cd BubbleMac
./build.sh
open Desktop/BubbleMac.app
```

Choose **Show Bubbles Now**, hold still for a moment, then move the pointer. To watch the whole effect hands-free, choose **Timing & Quit… → Preview Pop**. The bubbles burst after 1.5 seconds.

The build script compiles for your Mac, signs both bundles locally and verifies their signatures. The `Desktop` folder is inside the repository. To keep the app after removing the source folder, quit BubbleMac, copy `Desktop/BubbleMac.app` to Applications and open that copy.

## Controls

Close the settings window to leave BubbleMac running. Click the two-bubble icon in the menu bar to change the timing or quit.

| Menu item | What it does |
| --- | --- |
| Show Bubbles Now | Starts the overlay immediately on each connected display, including the menu bar. |
| Preview Pop | Shows the bubbles and triggers the pop automatically. |
| BubbleMac… | Reopens the settings window. |
| After 30 seconds, 1 minute, 2 minutes or 5 minutes | Sets the idle delay. The default is **2 minutes**. |
| Manual Only | Turns off automatic starts and keeps both previews available. |
| Quit BubbleMac | Removes the overlay and exits the menu bar app. |

**To start at login**, add the copy you plan to keep to **Open at Login** in System Settings. Keep it in that location.

**To reduce motion**, enable **Reduce motion** in macOS Accessibility settings. A short fade replaces the burst.

> **The desktop overlay passes clicks and keystrokes through to your apps.** Move the pointer to dismiss it without typing. BubbleMac leaves screen locking and display sleep to macOS.

## Screenshots

These frames use BubbleMac's own renderer over a sample gradient. On your Mac the overlay is transparent, so your wallpaper and windows stay visible.

| Drifting across the screen | Popping from left to right |
| --- | --- |
| [![Iridescent bubbles on a blue and peach gradient](docs/overlay.jpg)](docs/overlay.jpg) | [![Bubbles breaking into droplets near the pointer while others are still intact](docs/burst.jpg)](docs/burst.jpg) |

## Watching videos

With automatic start enabled, BubbleMac checks macOS sleep-prevention requests once a second. When it detects playback, it hides any automatic overlay and pauses the timer. After playback ends, the **full idle delay** starts again. Manual previews still work.

This check reads power requests locally. BubbleMac doesn't record your screen, inspect browser tabs or send data over the network. A muted video can still pause the timer. Players that skip the relevant request may go undetected, and presentations can pause the timer too. Common keep-awake tools such as Amphetamine and caffeinate are excluded.

## Optional macOS screen saver

The build also produces `BubbleMac.saver` in the repository root. To try it, run `open BubbleMac.saver` and follow the macOS installation prompts if offered. Select BubbleMac in the system screen saver settings. This version draws on a dark background. The interactive pop, playback check and menu bar timer belong to the desktop app.

## Troubleshooting

- **Nothing happens after two minutes.** Check the menu for **Manual Only** or **Auto-start paused during playback**. An earlier system lock or display sleep can hide the overlay. Try **Show Bubbles Now** to test it immediately.
- **The app disappeared when I closed the window.** Look for the bubbles in the menu bar. You can also reopen the app from Finder.
- **A build fails or an update doesn't appear.** Check that Swift 6 is active. Quit the running copy before rebuilding. If you copied the app to Applications, replace that copy after rebuilding.
- **To uninstall**, quit BubbleMac, remove its login item if you added one and move the app to the Trash. If you installed the separate screen saver, remove that bundle as well.

## Development

`main.swift` manages the menu, idle timer and overlay windows. `Bubbles.swift` draws the bubble surfaces and handles collisions. `Pop.swift` animates the fragments. `Playback.swift` handles playback detection and timer transitions. `Saver.swift` hosts the shared renderer in a macOS screen saver view.

Run the tests from the repository root. They don't open the desktop overlay.

```sh
swiftc -O -swift-version 6 -module-cache-path /tmp/BubbleMacCache Bubbles.swift Pop.swift Tests/PopTest.swift -o /tmp/BubbleMacPopTest
/tmp/BubbleMacPopTest /tmp/BubbleMacFrames.png
swiftc -O -swift-version 6 -module-cache-path /tmp/BubbleMacCache Playback.swift Tests/PlaybackTest.swift -o /tmp/BubbleMacPlaybackTest
/tmp/BubbleMacPlaybackTest --live
```

Open `/tmp/BubbleMacFrames.png` to inspect eight stages of the pop animation. Omit `--live` to skip the current Mac's playback status.

[Issues](https://github.com/sittipas/BubbleMac/issues) and pull requests are welcome. For a bug report, include your macOS and Swift versions, which bundle you used and steps to reproduce the problem.

## License

[MIT](LICENSE) © 2026 Sittipas Udompholkul. BubbleMac is an independent project inspired by the Windows 7 Bubbles screensaver.
