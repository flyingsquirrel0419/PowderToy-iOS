#!/usr/bin/env bash
# Build a native, unsigned iPhone/iPad IPA; no changes to system packages.
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
out="${IOS_BUILD_DIR:-"$root/.build-ios"}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
min="${IOS_DEPLOYMENT_TARGET:-16.0}"
[[ "$min" =~ ^[0-9]+\.[0-9]+$ ]] || { echo 'Deployment target must be major.minor' >&2; exit 2; }
bundle="${IOS_BUNDLE_ID:-io.github.flyingsquirrel0419.powdertoy}"
[[ "$bundle" =~ ^[a-zA-Z0-9]+([.-][a-zA-Z0-9]+)+$ ]] || { echo 'Invalid bundle identifier' >&2; exit 2; }
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
target="arm64-apple-ios$min"
for x in meson ninja pkg-config; do command -v "$x" >/dev/null || { echo "Missing $x (see ports/ios README)" >&2; exit 2; }; done
vcpkg="${POWDER_VCPKG_ROOT:-"$out/vcpkg"}"
triplet="arm64-ios-powder-${min//./-}"
if [[ -z "${IOS_DEP_PREFIX:-}" ]]; then
  if [[ ! -d "$vcpkg" ]]; then
    git clone --depth 1 --branch 2025.12.12 https://github.com/microsoft/vcpkg.git "$vcpkg"
  fi
  if [[ "$(git -C "$vcpkg" rev-parse HEAD)" != 84bab45d415d22042bd0b9081aea57f362da3f35 ]]; then
    echo "vcpkg checkout must use the pinned 2025.12.12 commit" >&2
    exit 2
  fi
  if [[ ! -x "$vcpkg/vcpkg" ]]; then "$vcpkg/bootstrap-vcpkg.sh" -disableMetrics; fi
  export VCPKG_DISABLE_METRICS=1
  export VCPKG_DEFAULT_BINARY_CACHE="$out/vcpkg-cache"
  mkdir -p "$VCPKG_DEFAULT_BINARY_CACHE"
  overlay="$out/triplets"
  mkdir -p "$overlay"
  cat > "$overlay/$triplet.cmake" <<TRIPLET
set(VCPKG_TARGET_ARCHITECTURE arm64)
set(VCPKG_CRT_LINKAGE dynamic)
set(VCPKG_LIBRARY_LINKAGE static)
set(VCPKG_CMAKE_SYSTEM_NAME iOS)
set(VCPKG_CMAKE_CONFIGURE_OPTIONS "-DCMAKE_OSX_DEPLOYMENT_TARGET=$min")
TRIPLET
  "$vcpkg/vcpkg" install sdl2 fftw3 libpng bzip2 jsoncpp --triplet="$triplet" --overlay-triplets="$overlay"
fi
prefix="${IOS_DEP_PREFIX:-"$vcpkg/installed/$triplet"}"
export PKG_CONFIG_PATH=
export PKG_CONFIG_LIBDIR="$prefix/lib/pkgconfig:$prefix/share/pkgconfig"
for lib in sdl2 fftw3f libpng16 bzip2 jsoncpp; do pkg-config --exists "$lib" || { echo "iOS dependency missing: $lib ($PKG_CONFIG_LIBDIR)" >&2; exit 2; }; done
sdlmain="$prefix/lib/libSDL2main.a"
# SDL2 UIKit main must precede SDL2 when linking static archives.
[[ -f "$sdlmain" ]] || { echo "SDL2main UIKit shim missing: $sdlmain" >&2; exit 2; }
cat > "$out/iphoneos.ini" <<CROSS
[binaries]
c = ['$(xcrun --sdk iphoneos --find clang)', '-target', '$target', '-isysroot', '$sdk']
cpp = ['$(xcrun --sdk iphoneos --find clang++)', '-target', '$target', '-isysroot', '$sdk']
ar = '$(xcrun --sdk iphoneos --find ar)'
strip = '$(xcrun --sdk iphoneos --find strip)'
pkg-config = '$(command -v pkg-config)'
[properties]
needs_exe_wrapper = true
pkg_config_libdir = ['$prefix/lib/pkgconfig', '$prefix/share/pkgconfig']
[host_machine]
system = 'ios'
subsystem = 'ios'
kernel = 'xnu'
cpu_family = 'aarch64'
cpu = 'arm64'
endian = 'little'
[built-in options]
cpp_link_args = ['-Wl,-force_load,$sdlmain']
CROSS
options=(-Dstatic=system -Dworkaround_elusive_bzip2=none -Dlua=none -Dhttp=false -Dlto=false -Dcan_install=no -Duse_bluescreen=no -Dbuild_render=false -Dapp_exe=PowderToy)
meson_dir="$out/meson-$triplet"
if [[ -f "$meson_dir/build.ninja" ]]; then
  meson setup --reconfigure "$meson_dir" "$root" "${options[@]}"
else
  meson setup "$meson_dir" "$root" --cross-file "$out/iphoneos.ini" "${options[@]}"
fi
meson compile -C "$meson_dir" PowderToy
app="$out/Payload/PowderToy.app"
mkdir -p "$app"
cp "$meson_dir/PowderToy" "$app/PowderToy"
sed -e "s/@BUNDLE_ID@/$bundle/g" -e "s/@MIN_IOS@/$min/g" "$root/ports/ios/Info.plist.in" >"$app/Info.plist"
bash "$root/ports/ios-ci/package.sh" "$app" "$out/PowderToy-unsigned.ipa"
