# Lucky Speeder (Spade Only)

> Support (Jailbreak/Jailed)  
> iOS 13.1+ | iPadOS 13.1+ | Mac Catalyst 13.1+ | visionOS 1.0+ | tvOS 13.2+  

## What's this

Hacking Applications: A Universal Game Speed Controller — **Spade mode only (gettimeofday hook)**.

This fork keeps only the Spade (♠) mode: it hooks `gettimeofday` and rescales the returned time. The other four modes (Heart/Club/Diamond/Star) and their dependencies (SpriteKit hook, hwbp clock_gettime hook, Unity il2cpp timeScale hook) have been removed, along with the new dark frosted-glass floating UI.

Click Forward, Backward to adjust the speed.

Use the preset chips or the +/- buttons to adjust speed. Custom numeric entry is planned for a later UI update.

Click Play, Pause to start or stop the speed change.

NOTE: Not all programs will work - you may need some luck.

## Demo Video

<https://github.com/user-attachments/assets/7937883f-74ab-450e-8a96-cf7ce4b8da43>

## How to use

Inject [LuckySpeeder.dylib](https://github.com/kekeimiku/LuckySpeeder/releases) into your IPA file.

Google Search: [How to inject dylib into ipa](https://www.google.com/search?q=How+to+inject+dylib+into+ipa)

PS: If you can use [TrollStore](https://github.com/opa334/TrollStore), [TrollFools](https://github.com/Lessica/TrollFools) is a great choice.

## Tested Games

[WarmSnow](https://apps.apple.com/us/app/warm-snow/id6447508479)

[Hearthstone](https://apps.apple.com/us/app/hearthstone/id625257520)

[Brotato](https://apps.apple.com/us/app/brotato/id6445884925)

[Subway Surfers](https://apps.apple.com/us/app/subway-surfers/id512939461)

[Laya's Horizon](https://apps.apple.com/us/app/layas-horizon/id1615116545)

[Kingdom Rush Tower Defense](https://apps.apple.com/us/app/kingdom-rush-tower-defense-td/id516378985)

[Tap Titans 2 - Hero Legends](https://apps.apple.com/us/app/tap-titans-2-hero-legends/id1120294802)

[Soul Knight](https://apps.apple.com/us/app/soul-knight/id1184159988)

And more...

## Platform Support

Since v0.0.6, I can no longer test on versions lower than iOS 15.

VisionOS and tvOS are currently experimental.

## Build

### Xcode (recommended)

Open `LuckySpeeder.xcodeproj` in Xcode and build the `LuckySpeeder` target for an iOS device SDK.

Command line:

```bash
xcodebuild -project LuckySpeeder.xcodeproj -target LuckySpeeder -sdk iphoneos -configuration Release CODE_SIGNING_ALLOWED=NO
```

### macOS legacy script

```bash
bash build.sh arm64-apple-ios
```

### Linux

```bash
wget https://github.com/theos/sdks/releases/download/master-146e41f/iPhoneOS16.5.sdk.tar.xz

tar -xf iPhoneOS16.5.sdk.tar.xz

clang -shared \
    -target arm64-apple-ios13.1 \
    -isysroot iPhoneOS16.5.sdk \
    -fobjc-arc \
    -O3 \
    -flto \
    -fvisibility=hidden \
    -Wl,-x \
    -fuse-ld=lld \
    fishhook.c LuckySpeeder.c LuckySpeederView.m Main.m \
    -framework Foundation \
    -framework UIKit \
    -framework CoreGraphics \
    -o LuckySpeeder.dylib
```

## Disclaimer

Use this program at your own risk.


## v0.1.0 architecture migration

The `develop` branch introduces an Xcode project and a `SpeedController` facade.
The existing Spade UI and timing implementation are intentionally retained during
this incremental migration. The wrapper header now contains declarations only;
its implementation lives in `LuckySpeederWrap.m`.

The Xcode project and CI workflow are an initial build scaffold. Device builds,
runtime behavior, scene lifecycle handling, and timing accuracy must be verified
on supported Apple platforms before treating this version as stable.
