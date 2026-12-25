# TDLib Prebuilt Artifacts

This repository builds and publishes prebuilt native `tdjson` binaries from
the unmodified upstream `tdlib/td` repository.

| Platform | Runner | Asset | Contents |
| --- | --- | --- | --- |
| Android (arm64-v8a) | `ubuntu-latest` | `android-arm64-v8a.zip` | `arm64-v8a/libtdjson.so` |
| Android (armeabi-v7a) | `ubuntu-latest` | `android-armeabi-v7a.zip` | `armeabi-v7a/libtdjson.so` |
| Linux (x64) | `ubuntu-latest` | `linux-x64.zip` | `libtdjson.so` |
| iOS (device arm64 + simulator arm64) | `macos-15` | `ios.xcframework.zip` | `tdjson.xcframework/` |
| macOS (arm64) | `macos-15` | `macos-arm64.zip` | `libtdjson.dylib` |
| Windows (x64) | `windows-2022` | `windows-x64.zip` | `tdjson.dll` |

## Automated Builds

`.github/workflows/build-tdjson.yml` runs on:

- pushes to `master` that touch the build scripts or workflow
- pull requests (read-only validation only)
- a daily schedule
- manual dispatch with a configurable upstream TDLib ref

CI builds all five platforms and publishes a release tagged
`tdlib-<version>-<upstream-sha12>` with `manifest.json` and `SHA256SUMS`.
If a platform job fails, the `publish` job still runs and uploads whichever
assets were produced; re-run the failed job afterwards to fill in the rest.

## Local Builds

`TD_COMMIT` defaults to upstream `master`; set it to a full TDLib commit for
a reproducible local build.

### Android

```sh
scripts/build-android-libs.sh arm64-v8a armeabi-v7a
```

Writes `dist/android-arm64-v8a.zip` and `dist/android-armeabi-v7a.zip`.
Requires the Android NDK (`ANDROID_NDK_HOME`).

### Linux

```sh
scripts/build-desktop-lib.sh linux dist/libtdjson.so x64
scripts/package-desktop-lib.sh dist/libtdjson.so linux-x64.zip dist
```

Requires `cmake`, `ninja`, `gperf`, `zlib1g-dev`, and `patchelf`.

### iOS

```sh
scripts/build-ios-xcframework.sh
```

Writes `dist/ios.xcframework.zip`. Requires Xcode, `cmake`, `ninja`, and
`gperf` on macOS.

### macOS

```sh
scripts/build-desktop-lib.sh macos dist/libtdjson.dylib arm64
scripts/package-desktop-lib.sh dist/libtdjson.dylib macos-arm64.zip dist
```

Requires Xcode, `cmake`, `ninja`, and `gperf` on an Apple Silicon Mac.

### Windows

```sh
scripts/build-desktop-lib.sh windows dist/tdjson.dll x64
scripts/package-desktop-lib.sh dist/tdjson.dll windows-x64.zip dist
```

Requires `VCPKG_INSTALLATION_ROOT` pointing at a vcpkg checkout.

## Platform Requirements

| Platform | Minimum version | Notes |
| --- | --- | --- |
| Android | Android 7.0 (API 24) | Built with `ANDROID_API=24` |
| iOS / iPadOS | iOS / iPadOS 15.0 | Device arm64 and simulator arm64 |
| macOS | macOS 14.0 | arm64 (Apple Silicon) |
| Windows | Windows 10 / 11 | x64 |
| Linux | No explicit distribution minimum | Built in CI on Ubuntu 24.04; artifacts depend on GTK 3 and the matching glibc. Use Ubuntu 24.04 or an equivalent environment |

## Build Notes

Windows x64 and Linux x64 artifacts are built directly from the unmodified
upstream TDLib source following its official CMake build flow, without
patches. They are not covered by any automated testing commitment from the
upstream TDLib CI.

## License

TDLib is developed by Telegram and distributed under its upstream license.
This repository only packages the native `tdjson` binary.
