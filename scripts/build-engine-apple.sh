#!/bin/sh
# Builds the Rust engine for iPhone, the simulator and the Mac tests. Run it on a Mac before opening the app.
set -eu
cd "$(dirname "$0")/../engine/rust"
PATH="$HOME/.cargo/bin:$PATH"
export IPHONEOS_DEPLOYMENT_TARGET=17.0 MACOSX_DEPLOYMENT_TARGET=14.0
# Xcode 27 leaves a stripped compiler plugin unreadable. This does not change the engine.
export CARGO_PROFILE_RELEASE_BUILD_OVERRIDE_STRIP=false
export RUSTFLAGS="--remap-path-prefix=$HOME/.cargo=/cargo --remap-path-prefix=$(cd ../.. && pwd)=/silicon"
rustup target add aarch64-apple-ios aarch64-apple-ios-sim aarch64-apple-darwin
set --
for target in aarch64-apple-ios aarch64-apple-ios-sim aarch64-apple-darwin; do
  cargo build --release --locked --lib --target "$target"
  set -- "$@" -library "target/$target/release/libsilicon_engine.a" -headers include
done
rm -rf ../../ios/SiliconEngine.xcframework
xcodebuild -create-xcframework "$@" -output ../../ios/SiliconEngine.xcframework
