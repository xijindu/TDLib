#!/usr/bin/env bash
set -euo pipefail

if [[ "$#" -lt 2 || "$#" -gt 3 ]]; then
  echo "usage: $0 <linux|macos|windows> OUTPUT_LIBRARY [ARCHITECTURE]" >&2
  exit 2
fi

PLATFORM="$1"
OUTPUT_LIBRARY="$2"
ARCHITECTURE="${3:-}"
# Each platform builds one architecture at a time on a runner of that
# architecture; macOS is arm64-only (Apple Silicon).
case "$PLATFORM" in
  windows)
    ARCHITECTURE="${ARCHITECTURE:-x64}"
    if [[ "$ARCHITECTURE" != "x64" ]]; then
      echo "error: unsupported $PLATFORM architecture: $ARCHITECTURE" >&2
      exit 2
    fi
    ;;
  linux)
    ARCHITECTURE="${ARCHITECTURE:-x64}"
    if [[ "$ARCHITECTURE" != "x64" ]]; then
      echo "error: unsupported $PLATFORM architecture: $ARCHITECTURE" >&2
      exit 2
    fi
    ;;
  macos)
    ARCHITECTURE="${ARCHITECTURE:-arm64}"
    if [[ "$ARCHITECTURE" != "arm64" ]]; then
      echo "error: macOS tdjson is always arm64, got: $ARCHITECTURE" >&2
      exit 2
    fi
    ;;
  *)
    echo "error: unsupported desktop platform: $PLATFORM" >&2
    exit 2
    ;;
esac

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TD_REPO="${TD_REPO:-https://github.com/tdlib/td.git}"
TD_COMMIT="${TD_COMMIT:-master}"
OPENSSL_VERSION="${OPENSSL_VERSION:-3.3.2}"
MACOS_MIN_VERSION="${MACOS_MIN_VERSION:-14.0}"
BUILD_ROOT="${BUILD_ROOT:-$ROOT/build/desktop-$PLATFORM-$ARCHITECTURE}"
TD_SOURCE="$BUILD_ROOT/td"
TD_BUILD="$BUILD_ROOT/td-build"

mkdir -p "$(dirname "$OUTPUT_LIBRARY")" "$BUILD_ROOT"

prepare_td_source() {
  if [[ ! -d "$TD_SOURCE/.git" ]]; then
    rm -rf "$TD_SOURCE"
    git init "$TD_SOURCE"
    git -C "$TD_SOURCE" remote add origin "$TD_REPO"
  fi
  git -C "$TD_SOURCE" config core.autocrlf false
  git -C "$TD_SOURCE" fetch origin "$TD_COMMIT"
  git -C "$TD_SOURCE" reset --hard FETCH_HEAD
  git -C "$TD_SOURCE" clean -fdx
  echo "==> TDLib $(git -C "$TD_SOURCE" rev-parse HEAD)"
}

build_macos_openssl() {
  local openssl_root="$BUILD_ROOT/openssl-$OPENSSL_VERSION"
  local openssl_source="$openssl_root/source"
  local openssl_prefix="$openssl_root/arm64"

  if [[ -s "$openssl_prefix/lib/libssl.a" && \
        -s "$openssl_prefix/lib/libcrypto.a" ]]; then
    echo "==> Reusing OpenSSL $OPENSSL_VERSION for macOS arm64"
    return
  fi

  mkdir -p "$openssl_root"
  if [[ ! -f "$openssl_root/source.tar.gz" ]]; then
    curl -fsSL \
      "https://github.com/openssl/openssl/releases/download/openssl-$OPENSSL_VERSION/openssl-$OPENSSL_VERSION.tar.gz" \
      -o "$openssl_root/source.tar.gz"
  fi
  rm -rf "$openssl_source" "$openssl_prefix"
  mkdir -p "$openssl_source"
  tar xzf "$openssl_root/source.tar.gz" -C "$openssl_source" \
    --strip-components=1

  echo "==> Building OpenSSL $OPENSSL_VERSION for macOS arm64"
  (
    cd "$openssl_source"
    ./Configure darwin64-arm64-cc no-shared no-tests no-apps no-docs \
      "-mmacosx-version-min=$MACOS_MIN_VERSION" --prefix="$openssl_prefix" --libdir=lib
    make -j"${TD_BUILD_JOBS:-2}" build_libs
    make install_dev
  )
}

build_linux_openssl() {
  local openssl_root="$BUILD_ROOT/openssl-$OPENSSL_VERSION"
  local openssl_source="$openssl_root/source"
  local openssl_prefix="$openssl_root/linux-$ARCHITECTURE"
  local target="linux-x86_64"

  if [[ -s "$openssl_prefix/lib/libssl.a" && \
        -s "$openssl_prefix/lib/libcrypto.a" ]]; then
    echo "==> Reusing static OpenSSL $OPENSSL_VERSION for Linux $ARCHITECTURE"
    return
  fi

  mkdir -p "$openssl_root"
  if [[ ! -f "$openssl_root/source.tar.gz" ]]; then
    curl -fsSL \
      "https://github.com/openssl/openssl/releases/download/openssl-$OPENSSL_VERSION/openssl-$OPENSSL_VERSION.tar.gz" \
      -o "$openssl_root/source.tar.gz"
  fi
  rm -rf "$openssl_source" "$openssl_prefix"
  mkdir -p "$openssl_source"
  tar xzf "$openssl_root/source.tar.gz" -C "$openssl_source" \
    --strip-components=1

  echo "==> Building OpenSSL $OPENSSL_VERSION for Linux $ARCHITECTURE"
  (
    cd "$openssl_source"
    ./Configure "$target" no-shared no-tests no-apps no-docs \
      -fPIC --prefix="$openssl_prefix" --libdir=lib
    make -j"${TD_BUILD_JOBS:-2}" build_libs
    make install_dev
  )
}

# The COFF machine field as hex (8664 = x64). It follows the "PE\0\0"
# signature, whose offset the DOS header stores at 0x3c. Every runner this
# builds on is little-endian, which is what lets od read the fields directly
# as words.
pe_machine_type() {
  local library="$1"
  local pe_offset signature
  pe_offset="$(od -An -tu4 -j 60 -N 4 "$library" | tr -d '[:space:]')"
  signature="$(od -An -tx1 -j "$pe_offset" -N 4 "$library" | tr -d '[:space:]')"
  if [[ "$signature" != 50450000 ]]; then
    echo "error: $library is not a PE image" >&2
    return 1
  fi
  od -An -tx2 -j "$((pe_offset + 4))" -N 2 "$library" | tr -d '[:space:]'
}

verify_library() {
  local library="$1"
  local symbols
  test -s "$library"
  case "$PLATFORM" in
    macos)
      symbols="$(nm -gU "$library")"
      for symbol in \
        _td_create_client_id \
        _td_send \
        _td_receive \
        _td_execute \
        _td_set_log_message_callback; do
        grep " $symbol$" <<<"$symbols" >/dev/null
      done
      test "$(lipo -archs "$library" | tr ' ' '\n' | sort | tr '\n' ' ')" = \
        "arm64 "
      otool -D -arch arm64 "$library" | \
        grep -Fx '@rpath/libtdjson.dylib' >/dev/null
      if otool -L "$library" | grep -Eq '/opt/homebrew|/usr/local'; then
        otool -L "$library" >&2
        return 1
      fi
      ;;
    windows)
      # The workflow verifies exports by loading the DLL with GetProcAddress;
      # here only the PE machine type is cheap enough to confirm in bash.
      local pe_machine
      pe_machine="$(pe_machine_type "$library")"
      if [[ "$pe_machine" != 8664 ]]; then
        echo "error: expected PE machine 8664, got: $pe_machine" >&2
        return 1
      fi
      ;;
    linux)
      local elf_magic elf_class elf_machine soname
      elf_magic="$(od -An -tx1 -N 4 "$library" | tr -d '[:space:]')"
      elf_class="$(od -An -tu1 -j 4 -N 1 "$library" | tr -d '[:space:]')"
      elf_machine="$(od -An -tu2 -j 18 -N 2 "$library" | tr -d '[:space:]')"
      if [[ "$elf_magic" != 7f454c46 || "$elf_class" != 2 || "$elf_machine" != 62 ]]; then
        echo "error: $library is not an ELF64 x86-64 image (magic=$elf_magic class=$elf_class machine=$elf_machine)" >&2
        return 1
      fi
      soname="$(patchelf --print-soname "$library")"
      if [[ "$soname" != "libtdjson.so" ]]; then
        echo "error: expected SONAME libtdjson.so, got: $soname" >&2
        return 1
      fi
      symbols="$(nm -D --defined-only "$library")"
      for symbol in \
        td_create_client_id \
        td_send \
        td_receive \
        td_execute \
        td_set_log_message_callback; do
        grep " $symbol$" <<<"$symbols" >/dev/null
      done
      if ldd "$library" | grep -Eq 'libssl|libcrypto'; then
        echo "error: $library dynamically links OpenSSL" >&2
        ldd "$library" >&2
        return 1
      fi
      ;;
  esac
}

prepare_td_source
rm -rf "$TD_BUILD"

case "$PLATFORM" in
  linux)
    build_linux_openssl
    openssl_prefix="$BUILD_ROOT/openssl-$OPENSSL_VERSION/linux-$ARCHITECTURE"
    cmake -S "$TD_SOURCE" -B "$TD_BUILD" -G Ninja \
      -DCMAKE_BUILD_TYPE=Release \
      -DTD_ENABLE_LTO=OFF \
      -DOPENSSL_USE_STATIC_LIBS=TRUE \
      -DOPENSSL_INCLUDE_DIR="$openssl_prefix/include" \
      -DOPENSSL_SSL_LIBRARY="$openssl_prefix/lib/libssl.a" \
      -DOPENSSL_CRYPTO_LIBRARY="$openssl_prefix/lib/libcrypto.a"
    cmake --build "$TD_BUILD" --target tdjson \
      --parallel "${TD_BUILD_JOBS:-2}"
    built_library="$(find "$TD_BUILD" -type f -name 'libtdjson.so*' -print -quit)"
    ;;
  macos)
    build_macos_openssl
    openssl_prefix="$BUILD_ROOT/openssl-$OPENSSL_VERSION/arm64"
    macos_sdk="$(xcrun --sdk macosx --show-sdk-path)"
    cmake -S "$TD_SOURCE" -B "$TD_BUILD" -G Ninja \
      -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_OSX_ARCHITECTURES=arm64 \
      -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOS_MIN_VERSION" \
      -DTD_ENABLE_LTO=OFF \
      -DOPENSSL_USE_STATIC_LIBS=TRUE \
      -DOPENSSL_INCLUDE_DIR="$openssl_prefix/include" \
      -DOPENSSL_SSL_LIBRARY="$openssl_prefix/lib/libssl.a" \
      -DOPENSSL_CRYPTO_LIBRARY="$openssl_prefix/lib/libcrypto.a" \
      -DZLIB_INCLUDE_DIR="$macos_sdk/usr/include" \
      -DZLIB_LIBRARY="$macos_sdk/usr/lib/libz.tbd"
    cmake --build "$TD_BUILD" --target tdjson \
      --parallel "${TD_BUILD_JOBS:-2}"
    built_library="$(find "$TD_BUILD" -type f -name 'libtdjson*.dylib' -print -quit)"
    ;;
  windows)
    : "${VCPKG_INSTALLATION_ROOT:?VCPKG_INSTALLATION_ROOT is required on Windows}"
    vcpkg_toolchain="$(cygpath -m "$VCPKG_INSTALLATION_ROOT/scripts/buildsystems/vcpkg.cmake")"
    cmake_architecture=x64
    # Newer GitHub Windows runner images may provide Visual Studio 2026
    # instead of Visual Studio 2022, so follow whichever generation exists.
    vs_generator='Visual Studio 17 2022'
    if [[ -d "$(cygpath -u 'C:\Program Files\Microsoft Visual Studio\18')" ]]; then
      vs_generator='Visual Studio 18 2026'
    fi
    cmake -S "$TD_SOURCE" -B "$TD_BUILD" \
      -G "$vs_generator" -A "$cmake_architecture" \
      -DCMAKE_TOOLCHAIN_FILE="$vcpkg_toolchain" \
      -DVCPKG_TARGET_TRIPLET="$ARCHITECTURE-windows-static" \
      -DTD_ENABLE_LTO=OFF
    cmake --build "$TD_BUILD" --target tdjson --config Release \
      --parallel "${TD_BUILD_JOBS:-2}"
    built_library="$(find "$TD_BUILD" -type f -iname 'tdjson.dll' -print -quit)"
    ;;
esac

if [[ -z "${built_library:-}" || ! -s "$built_library" ]]; then
  echo "error: tdjson library was not produced for $PLATFORM" >&2
  exit 1
fi

cp "$built_library" "$OUTPUT_LIBRARY"
if [[ "$PLATFORM" == macos ]]; then
  install_name_tool -id '@rpath/libtdjson.dylib' "$OUTPUT_LIBRARY"
elif [[ "$PLATFORM" == linux ]]; then
  # TDLib sets a versioned SOVERSION; normalize it so the single packaged
  # libtdjson.so can be linked against and loaded without extra symlinks.
  patchelf --set-soname libtdjson.so "$OUTPUT_LIBRARY"
fi
verify_library "$OUTPUT_LIBRARY"
echo "Built $PLATFORM $ARCHITECTURE tdjson: $OUTPUT_LIBRARY"
