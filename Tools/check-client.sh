#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p .build/verify
dir="$PWD/.build/verify"
swiftc -swift-version 6 -module-name SiliconCore -parse-as-library -emit-library -emit-module \
  -emit-module-path "$dir/SiliconCore.swiftmodule" Core/Sources/SiliconCore/*.swift -o "$dir/libSiliconCore.dylib"
swiftc -swift-version 6 -parse-as-library -I "$dir" -L "$dir" -lSiliconCore \
  App/GameSession.swift Tools/VerifyClient.swift -o "$dir/check-client"
"$dir/check-client"
