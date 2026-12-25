#!/bin/sh
# Builds the Rust engine for the app, on Linux or a Mac, with Rust's own tools only: no Xcode, no Apple SDK.
#   sh scripts/build-engine-apple.sh           ios/SiliconEngine.xcframework (iPhone, simulator, Mac). It is committed.
#   sh scripts/build-engine-apple.sh --linux   ios/.engine-linux/libsilicon_engine.a for the app logic tests. It is not.
#   --check    only compares with the sources; exit 1 if they differ. Needs sh and shasum or sha256sum, nothing else.
#   --force    builds even if nothing changed.
set -eu
export LC_ALL=C
cd "$(dirname "$0")/.."
root=$(pwd -P) crate=engine/rust kind=apple mode=build
for option; do case $option in
  --linux) kind=linux ;; --check) mode=check ;; --force) mode=force ;;
  *) echo "Unknown option $option. Use --linux, --check or --force." >&2; exit 64 ;;
esac; done
if [ $kind = apple ]; then output=ios/SiliconEngine.xcframework record=ios/SiliconEngine.sha256
else output=ios/.engine-linux/libsilicon_engine.a record=ios/.engine-linux/sha256; fi

sum() { if command -v shasum >/dev/null; then shasum -a 256 "$@"; else sha256sum "$@"; fi; }
sources() { { echo scripts/build-engine-apple.sh; echo scripts/engine-pack.rs; find $crate/Cargo.toml $crate/Cargo.lock $crate/rust-toolchain.toml $crate/include $crate/src -type f ! -name '.*'; } | sort; }
# The record lists every source and every built file. A file it does not list cannot change the engine: Rust only reads
# a new file if a listed one names it. The two exceptions are files that Cargo finds by itself.
stale() {
  for extra in $crate/build.rs $crate/.cargo; do [ ! -e $extra ] || { echo "$extra is not covered by this script."; return; }; done
  [ -s $record ] || { echo "$record is missing."; return; }
  result=$(sum -c $record 2>&1) || echo "$result" | grep -v ': OK$' || echo 'The checksums could not be read.'
}
reason=$(stale)
case $mode in
  check) [ -z "$reason" ] && exit; echo "$output does not match its sources. Run sh scripts/build-engine-apple.sh$([ $kind = apple ] || echo ' --linux')." >&2; echo "$reason" >&2; exit 1 ;;
  build) [ -n "$reason" ] || { echo "$output is up to date."; exit; } ;;
esac

if grep -rnE 'include(_str|_bytes)?!|#\[path' $crate/src; then echo "The record cannot follow files named this way." >&2; exit 1; fi
for name in $(env | sed -n 's/^\(CARGO_PROFILE_[A-Z_]*\)=.*/\1/p') RUSTFLAGS RUSTUP_TOOLCHAIN; do unset "$name"; done
export PATH="${CARGO_HOME:-$HOME/.cargo}/bin:$PATH" IPHONEOS_DEPLOYMENT_TARGET=17.0 MACOSX_DEPLOYMENT_TARGET=14.0
# Paths of this computer must not end up in the engine, or two computers would build different bytes.
CARGO_ENCODED_RUSTFLAGS=$(printf '%s\037%s' "--remap-path-prefix=${CARGO_HOME:-$HOME/.cargo}=/cargo" "--remap-path-prefix=$root=/silicon")
# Xcode 27 leaves a stripped compiler plugin unreadable. This does not change the engine.
export CARGO_ENCODED_RUSTFLAGS CARGO_PROFILE_RELEASE_BUILD_OVERRIDE_STRIP=false
if [ $kind = apple ]; then targets='aarch64-apple-ios aarch64-apple-ios-sim aarch64-apple-darwin'
else
  # Tests need the same results, not the same speed. Only link-time optimisation and code splitting differ from release;
  # overflow checks and panics stay as they are.
  targets=x86_64-unknown-linux-gnu; export CARGO_PROFILE_RELEASE_LTO=off CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16
fi
before=$(sum $(sources))
work=$(mktemp -d "$root/ios/.engine-work.XXXXXX")
trap 'rm -rf "$work"' EXIT; trap 'exit 1' HUP INT TERM
cd $crate
sysroot=$(rustc --print sysroot)
for target in $targets; do [ -d "$sysroot/lib/rustlib/$target/lib" ] || rustup target add "$target"; done
# Cargo takes one lock per target folder, so each target gets its own folder and all build at once.
for target in $targets; do
  { cargo rustc --release --locked --lib --crate-type staticlib --target "$target" --target-dir "target/app/$target" >"$work/$target.log" 2>&1 && : >"$work/$target.ok"; } &
done
wait
for target in $targets; do [ -e "$work/$target.ok" ] || { cat "$work/$target.log" >&2; echo "The engine did not build for $target." >&2; exit 1; }; done
cd "$root"
built() { echo "$crate/target/app/$1/$1/release/libsilicon_engine.a"; }

if [ $kind = linux ]; then
  cp "$(built $targets)" "$work/libsilicon_engine.a"
  files=$output
else
  host=$(rustc -vV | sed -n 's/^host: //p')
  rustc --edition 2024 -O -o "$work/pack" scripts/engine-pack.rs
  slice() { # folder, target, Mach-O platform number, oldest system
    mkdir -p "$work/new/$1/Headers"
    cp $crate/include/* "$work/new/$1/Headers/"
    LD_LIBRARY_PATH="$sysroot/lib" DYLD_FALLBACK_LIBRARY_PATH="$sysroot/lib" "$sysroot/lib/rustlib/$host/bin/rust-objcopy" --strip-debug -D "$(built "$2")" "$work/$1.a"
    "$work/pack" "$work/$1.a" "$work/new/$1/libsilicon_engine.a" $crate/include/silicon_engine.h "$3" "$4" "$root" "$HOME"
  }
  slice ios-arm64 aarch64-apple-ios 2 17.0
  slice ios-arm64-simulator aarch64-apple-ios-sim 7 17.0
  slice macos-arm64 aarch64-apple-darwin 1 14.0
  # The same file that `xcodebuild -create-xcframework` writes.
  entry() { printf '\t\t<dict>\n\t\t\t<key>BinaryPath</key>\n\t\t\t<string>libsilicon_engine.a</string>\n\t\t\t<key>HeadersPath</key>\n\t\t\t<string>Headers</string>\n\t\t\t<key>LibraryIdentifier</key>\n\t\t\t<string>%s</string>\n\t\t\t<key>LibraryPath</key>\n\t\t\t<string>libsilicon_engine.a</string>\n\t\t\t<key>SupportedArchitectures</key>\n\t\t\t<array>\n\t\t\t\t<string>arm64</string>\n\t\t\t</array>\n\t\t\t<key>SupportedPlatform</key>\n\t\t\t<string>%s</string>\n%s\t\t</dict>\n' "$1" "$2" "${3:-}"; }
  { printf '<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n<plist version="1.0">\n<dict>\n\t<key>AvailableLibraries</key>\n\t<array>\n'
    entry ios-arm64 ios
    entry ios-arm64-simulator ios "$(printf '\t\t\t<key>SupportedPlatformVariant</key>\n\t\t\t<string>simulator</string>\n_')"
    entry macos-arm64 macos
    printf '\t</array>\n\t<key>CFBundlePackageType</key>\n\t<string>XFWK</string>\n\t<key>XCFrameworkFormatVersion</key>\n\t<string>1.0</string>\n</dict>\n</plist>\n'
  } | sed 's/^_//' >"$work/new/Info.plist"
  files=$(cd "$work/new" && find . -type f | sed "s|^\.|$output|" | sort)
fi
[ "$before" = "$(sum $(sources))" ] || { echo "The sources changed during the build. Run it again." >&2; exit 1; }
rm -f $record
if [ $kind = linux ]; then mkdir -p ios/.engine-linux; mv "$work/libsilicon_engine.a" $output
else rm -rf $output; mv "$work/new" $output; fi
{ echo "$before"; sum $files; } >"$work/record"
mv "$work/record" $record
echo "Built $output."
