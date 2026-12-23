# TDLib Prebuilt Artifacts

This repository builds and publishes prebuilt native `tdjson` binaries from
the unmodified upstream `tdlib/td` repository for four platforms:

| Platform | Runner | Asset | Contents |
| --- | --- | --- | --- |
| Android (arm64-v8a) | `ubuntu-latest` | `android-arm64-v8a.zip` | `arm64-v8a/libtdjson.so` |
| iOS (device + simulator) | `macos-15` | `ios.xcframework.zip` | `tdjson.xcframework/` |
| macOS (universal arm64+x86_64) | `macos-15` | `macos-universal.zip` | `libtdjson.dylib` |
| Windows (x64) | `windows-2022` | `windows-x64.zip` | `tdjson.dll` |

## Automated Builds

`.github/workflows/build-tdjson.yml` runs on:

- pushes to `master` that touch the build scripts or workflow
- pull requests (read-only validation only)
- a daily schedule
- manual dispatch with a configurable upstream TDLib ref

Each platform builds independently. If one platform's job fails or is
cancelled (for example due to limited macOS runner capacity), the `publish`
job still runs and uploads whichever platform assets were produced. Re-running
the failed job afterwards lets the publish step upload the missing asset to
the same release.

Releases are tagged `tdlib-<version>-<upstream-sha12>` and always contain a
`manifest.json` and `SHA256SUMS` alongside the platform zips.

## Local Builds

`TD_COMMIT` defaults to upstream `master`; set it to a full TDLib commit for
a reproducible local build.

### Android

```sh
scripts/build-android-libs.sh arm64-v8a
```

Writes `dist/android-arm64-v8a.zip`. Requires the Android NDK
(`ANDROID_NDK_HOME`).

### iOS

```sh
scripts/build-ios-xcframework.sh
```

Writes `dist/ios.xcframework.zip`. Requires Xcode on macOS.

### macOS

```sh
scripts/build-desktop-lib.sh macos dist/libtdjson.dylib universal
scripts/package-desktop-lib.sh dist/libtdjson.dylib macos-universal.zip dist
```

### Windows

```sh
scripts/build-desktop-lib.sh windows dist/tdjson.dll x64
scripts/package-desktop-lib.sh dist/tdjson.dll windows-x64.zip dist
```

Requires `VCPKG_INSTALLATION_ROOT` pointing at a vcpkg checkout.

## License

TDLib is developed by Telegram and distributed under its upstream license.
This repository only packages the native `tdjson` binary.
