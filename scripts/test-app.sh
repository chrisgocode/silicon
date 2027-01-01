#!/bin/bash
# Runs the app's logic tests on Linux. Arguments go to the test runner, for example: scripts/test-app.sh --filter Syncing
# It needs Swift 6.4.4 for Debian 13 from swift.org in /opt/swift-6.4.4 (or $SWIFT_HOME) and the files of Debian's libsqlite3-dev.
# BUILD_JOBS=3 keeps the compiler small while something else needs the memory.
set -euo pipefail
cd "$(dirname "$0")/../ios"
export PATH="${SWIFT_HOME:-/opt/swift-6.4.4}/usr/bin:$PATH"
command -v swift >/dev/null || { echo "No Swift in ${SWIFT_HOME:-/opt/swift-6.4.4}. The first lines of this script say what it needs."; exit 1; }
products=.build/out/Products/Debug-linux-$(uname -m) log=.build/test.log child= shop_child= started=$SECONDS
mkdir -p .build
# Memory instead of disk: the tests write thousands of small databases.
TMPDIR=$(mktemp -d "$([ -w /dev/shm ] && echo /dev/shm || echo /tmp)/silicon-XXXXXX"); export TMPDIR
# Package.resolved would only name the Linux stand-in for CryptoKit. Package.swift pins that exactly, and Xcode must not see the file.
trap 'kill $child $shop_child 2>/dev/null || true; rm -rf "$TMPDIR" Package.resolved' EXIT
trap 'exit 130' INT TERM
# Ends the whole process group after a time limit, so nothing that hangs stays behind.
limited() { timeout -k 5 "$@" & child=$!; local code=0; wait "$child" || code=$?; child=; return $code; }

# Screens need Apple's SDK to compile, but typing errors show without it.
find App UITests Sources Tests -name '*.swift' -print0 | xargs -0 swiftc -frontend -parse

../scripts/build-engine-apple.sh --linux
# SwiftPM does not notice a new engine library.
[ ! .engine-linux/libsilicon_engine.a -nt "$products/SiliconGameTests.so" ] || rm -f "$products/SiliconGameTests.so"

limited "${BUILD_LIMIT:-900}" swift build --build-tests ${BUILD_JOBS:+-j "$BUILD_JOBS"} >.build/build.log 2>&1 || { code=$?; grep -A6 'error:' .build/build.log || tail -30 .build/build.log; echo "The build failed ($code). Everything it said: ios/.build/build.log"; exit 1; }
echo "Built after $((SECONDS - started)) s"

run() { timeout -k 5 "${TEST_LIMIT:-180}" "$products/SiliconGameTests-test-runner" --testing-library swift-testing "$@"; }
code=0
if [ $# -gt 0 ]; then limited "${TEST_LIMIT:-180}" "$products/SiliconGameTests-test-runner" --testing-library swift-testing "$@" >"$log" 2>&1 || code=$?; else
  # Tests share one thread within a process, and each may take a minute at most. Three processes with a third of the work each keep well below that.
  # Everything about the Hub, jobs and four sections runs once more with fixed prices.
  late='CompanionsTests|PictureTests' posts='OutpostsTests' skies='UniversesTests' hub='HubTests|NetworksTests' shop='SkillsTests|DesignsTests' play='MachinesTests|PlayTests'
  { one=0; run --filter "$late" || one=$?; run --filter "$hub" || one=$?; SILICON_RULES=networks.2 run --filter "$hub" || one=$?; exit $one; } >"$log.late" 2>&1 & child=$!
  { one=0; run --filter "$shop" || one=$?; run --filter "$play" || one=$?; run --filter "$skies" || one=$?; exit $one; } >"$log.shop" 2>&1 & shop_child=$!
  run --skip "$late|$posts|$skies|$hub|$shop|$play" >"$log" 2>&1 || code=$?
  run --filter "$posts" >>"$log" 2>&1 || code=$?
  wait $shop_child || code=$?; wait $child || code=$?; child= shop_child=
  cat "$log.late" "$log.shop" >>"$log"; rm -f "$log.late" "$log.shop"
fi
grep -aE '^.{0,12}(✘|↳)|Fatal error|Test run with' "$log" | grep -avE 'Testing Library Version|Target Platform' | cut -c1-600 || true
if [ $code -ge 124 ] && [ $code -ne 134 ]; then
  echo "Stopped after the time limit or by a signal ($code). Started but not finished:"
  comm -23 <(grep -aoP '◇ Test \K\w+(?=\(.*started)' "$log" | sort -u) <(grep -aoP '[✔✘] Test \K\w+(?=\(.* after )' "$log" | sort -u)
fi
awk '/^ *#if canImport\((Security|StoreKit)\)/ { apple = 1 } /^ *#endif/ { apple = 0 } apple && /@Test/ { n++ } END { print n + 0 " tests are left out here: they need Apple'"'"'s Keychain or a live server. A Mac builds them." }' $(find Tests -name '*.swift')
[ $code -eq 0 ] || echo "Failed ($code). Everything it said: ios/$log"
exit $code
