# Mithka Native TDLib Artifacts

This repository hosts prebuilt native `tdjson` artifacts used by Mithka. Every
artifact is built directly from an unmodified upstream `tdlib/td` commit; this
repository contains no TDLib patches or build-time source modifications.

The main Mithka app repository contains the Flutter app and its Dart TDLib
adapter. This repository exists only to build and publish platform-specific
TDLib binaries without putting large native binaries in the app checkout.

## Release Assets

Current app setup expects:

- `android-arm64-v8a.zip`
- `ios.xcframework.zip`
- `macos-universal.zip`
- `windows-x64.zip`
- `manifest.json`
- `SHA256SUMS`

Each Android zip contains its ABI directory at the root:

```text
arm64-v8a/
  libtdjson.so
```

The iOS zip should contain `tdjson.xcframework` at its root:

```text
tdjson.xcframework/
  Info.plist
  ios-arm64/
  ios-arm64-simulator/
```

Each desktop zip contains one runtime library at its root:

```text
libtdjson.dylib
tdjson.dll
```

`manifest.json` records the exact upstream commit, the
packaging-workflow commit, build definition digest, archive digests, and digest
of every packaged file. `SHA256SUMS` provides a standard checksum list for all
release files.

## Automated Builds

`.github/workflows/build-tdjson.yml` resolves the current `tdlib/td` `master`
commit (or a manually supplied ref), reads the TDLib version from upstream,
validates that the official source configures and prepares generated files, and
publishes an immutable release tagged
`tdlib-<version>-<sha12>-build-<build-sha12>-v<schema>` only when that exact
upstream source and build definition do not already have a complete release.

The workflow runs on pushes to `master` that touch the build scripts or
workflow, on pull requests for read-only validation, daily on a schedule, and
on manual request. Pull requests and manual `validate_only: true` runs execute
only read-only validation. Native artifact publication remains restricted to
canonical `master`.

The release publishes all assets consumed by the Mithka app CI (the complete
list above). Mithka pins this exact release tag, so historical app builds keep
using their original TDLib binaries. Releases are never deleted by the build
workflow. A manual `force=true` run publishes a separate
`-rebuild-<run-id>-<attempt>` release instead of replacing the original
artifacts.

## Telegram TgVoip iOS

`.github/workflows/build-tgvoip-ios.yml` builds the same `TgVoipWebrtc` Bazel
target used by the official Telegram iOS client. It publishes an immutable,
non-latest release tagged `tgvoip-telegram-ios-<sha12>` with this asset:

```text
tgvoip-ios.xcframework.zip
```

The workflow is manual because the Mithka app pins the full release URL. Run it
with `telegram_ref=master` for the current official client commit, or provide an
exact Telegram iOS commit for a reproducible rebuild.

## Local Builds

`TD_COMMIT` defaults to upstream `master`; set it to a full TDLib commit for a
reproducible local build. Published releases always use the full commit resolved
by the workflow.

### Android

```sh
scripts/build-android-libs.sh arm64-v8a
```

The script writes `dist/android-<abi>.zip`.

### iOS

```sh
scripts/build-ios-xcframework.sh
```

To package an existing framework instead:

```sh
scripts/package-ios-xcframework.sh /path/to/tdjson.xcframework
```

Then upload `dist/ios.xcframework.zip` to a GitHub Release.

### Desktop

```sh
scripts/build-desktop-lib.sh macos dist/libtdjson.dylib
scripts/build-desktop-lib.sh windows dist/tdjson.dll x64
scripts/package-desktop-lib.sh \
  dist/libtdjson.dylib macos-universal.zip dist
```

## License

TDLib is developed by Telegram and distributed under its upstream license.
This repository only packages the native `tdjson` binary for Mithka builds.
