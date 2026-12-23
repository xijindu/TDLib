# TDLib Prebuilt Artifacts

This repository builds and publishes prebuilt native `tdjson` binaries from
the unmodified upstream `tdlib/td` repository.

| Platform | Runner | Asset | Contents |
| --- | --- | --- | --- |
| Android (arm64-v8a) | `ubuntu-latest` | `android-arm64-v8a.zip` | `arm64-v8a/libtdjson.so` |
| Windows (x64) | `windows-2022` | `windows-x64.zip` | `tdjson.dll` |
| iOS (device + simulator) | manual (Mac) | `ios.xcframework.zip` | `tdjson.xcframework/` |
| macOS (universal arm64+x86_64) | manual (Mac) | `macos-universal.zip` | `libtdjson.dylib` |

iOS and macOS are **not built in CI**: GitHub-hosted macOS runners are
capacity-limited on free plans and get cancelled while queued. Build them
locally on a Mac and upload the resulting zips to the release manually.

## Automated Builds

`.github/workflows/build-tdjson.yml` runs on:

- pushes to `master` that touch the build scripts or workflow
- pull requests (read-only validation only)
- a daily schedule
- manual dispatch with a configurable upstream TDLib ref

CI builds Android and Windows, then publishes a release tagged
`tdlib-<version>-<upstream-sha12>` with `manifest.json` and `SHA256SUMS`.
If a platform job fails, the `publish` job still runs and uploads whichever
assets were produced; re-run the failed job afterwards to fill in the rest.

## Manual iOS / macOS Builds

On a Mac:

```sh
scripts/build-ios-xcframework.sh
scripts/build-desktop-lib.sh macos dist/libtdjson.dylib universal
scripts/package-desktop-lib.sh dist/libtdjson.dylib macos-universal.zip dist
```

Then upload both zips to the matching release:

```sh
gh release upload tdlib-<version>-<sha12> dist/ios.xcframework.zip dist/macos-universal.zip
```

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
