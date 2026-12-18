# OneHandPlus

A Samsung **One Hand Operation+** inspired gesture sidebar and Quick Tools overlay tweak for jailbroken iOS (**iOS 9.0 – 16+**, 64-bit `arm64` / `arm64e`, **Rootful & Rootless**).

## Features
- **Edge Gesture Handle**: Right-edge transparent capture bar so system/app back-swipes don't steal your gesture.
- **3-Direction Short & Long Swipes**: Straight Left, Diagonal Up, Diagonal Down (plus optional **Easy Mode**).
- **Seamless Teardrop Indicator**: Smoothly morphs out of the rounded sidebar with live Taptic feedback and an action label above your finger.
- **Adaptive Sidebar Colors**:
  - **High Contrast (Heavier)**: Live inverse color of content behind the handle.
  - **Auto B/W (Lighter)**: 15fps black/white contrast switching with automatic icon inversion.
  - **Custom Palette**: Full color spectrum/opacity picker + **AMOLED Mode**.
- **Double-Tap Lock & Edit Reposition**: Double-tap the handle to lock gestures while gaming/scrolling, or long-pull straight in to drag its vertical position.
- **Rich Actions & Quick Tools**: True Home press, App Switcher, Previous App, Screenshot (auto-hiding Quick Tools), Flashlight, Rotation Lock, Control/Notification Center, Media Play/Pause, Volume, and **per-gesture Custom App Launcher**.

## Installation (Sileo / Zebra / Filza)
Download the `.deb` matching your jailbreak from [Releases](https://github.com/zero-ahmed/OneHandPlus/releases) and open/install via **Sileo**, **Zebra**, or **Filza**:
- **Rootless** (Dopamine, palera1n rootless, nathanlr): `com.zeroahmed.onehandplus_1.0.0_iphoneos-arm64.deb`
- **Rootful** (palera1n rootful, checkra1n, unc0ver): `com.zeroahmed.onehandplus_1.0.0_iphoneos-arm.deb`

Respring after installation and configure under **Settings → OneHandPlus**.

## Building from Source (Theos)
```sh
# Rootless (iphoneos-arm64)
make clean && make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless THEOS_PACKAGE_ARCH=iphoneos-arm64

# Rootful (iphoneos-arm)
make clean && make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME= THEOS_PACKAGE_ARCH=iphoneos-arm
```
Or run `./build_releases.sh` to build both rootless and rootful `.deb` packages.

## Support / Donations
I'm not taking any donations for open-source stuff — I'm only available for hire. If you still want to donate, please donate to Gaza 🇵🇸
