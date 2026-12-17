#!/bin/sh
# Runs the iPad UI tests in a simulator. They screenshot the window in landscape and portrait; the screenshots are
# kept in the run's result bundle, ios/build/UITests.xcresult, with each test's screen recording. When the run fails,
# xcodebuild's own reasons are printed: a test that never reports, because the app or the runner died, is named only
# there.
#
# Each run drives a simulator of its own: a copy of the one chosen, erased first and deleted afterward. A simulator
# that is used again keeps what earlier runs saved, and the CI Macs run several jobs at once, which would otherwise
# share one simulator. On the CI Macs (toolkit-ci-runner's simulator.sh installed), a run instead borrows one of the
# Mac's simulators, which stays booted between jobs and is reset rather than erased: booting one costs minutes of CPU.
#
# IPAD_SIMULATOR    name of the simulator to use (default: a SIMULATOR_FAMILY device on the newest iOS)
# SIMULATOR_FAMILY  iPad (the default) or iPhone
# CI_SIMULATOR      the CI Mac's simulator.sh; /nonexistent makes a run there use a copy of its own
# ONLY              tests to run, space-separated, such as "LayoutUITests/testInspectorInLandscape"
set -eu

cd "$(dirname "$0")/.."

SOURCE="$(scripts/ipad-simulator-id.sh)"
[ -n "$SOURCE" ] || { echo "Running the UI tests failed: no ${SIMULATOR_FAMILY:-iPad} simulator is installed." >&2; exit 1; }

CI_SIMULATOR="${CI_SIMULATOR:-/usr/local/libexec/ci-slots/simulator.sh}"
LOG="$(mktemp)"
DEVICE=""
[ -x "$CI_SIMULATOR" ] && DEVICE="$("$CI_SIMULATOR" checkout "$SOURCE")"
if [ -n "$DEVICE" ]; then
    give_back() {
        "$CI_SIMULATOR" checkin "$DEVICE" >/dev/null 2>&1 || true
        rm -f "$LOG"
    }
    trap give_back EXIT
    echo "Running the UI tests on simulator $DEVICE, borrowed from the CI Mac (kept booted, reset)..."
else
    DEVICE="$(xcrun simctl clone "$SOURCE" "UI tests $$")" \
        || { echo "Running the UI tests failed: simulator $SOURCE couldn't be copied (is it booted?)." >&2; exit 1; }
    remove_copy() {
        xcrun simctl shutdown "$DEVICE" >/dev/null 2>&1 || true
        xcrun simctl delete "$DEVICE" >/dev/null 2>&1 || true
        rm -f "$LOG"
    }
    trap remove_copy EXIT
    xcrun simctl erase "$DEVICE"
    echo "Running the UI tests on simulator $DEVICE, a fresh copy of $SOURCE..."
fi
trap 'exit 1' INT TERM

set -- -project ios/Pluck.xcodeproj -scheme Pluck-iPad \
    -destination "platform=iOS Simulator,id=$DEVICE" -derivedDataPath ios/build CODE_SIGNING_ALLOWED=NO
RESULT=ios/build/UITests.xcresult
rm -rf "$RESULT"
set -- "$@" -resultBundlePath "$RESULT"
for test in ${ONLY:-}; do set -- "$@" -only-testing:"PluckUITests/$test"; done

STATUS=0
xcodebuild test "$@" > "$LOG" 2>&1 || STATUS=$?
grep -E " error: |Test Case .*(passed|failed)|\*\* TEST" "$LOG" || tail -n 20 "$LOG"
if [ "$STATUS" -ne 0 ]; then
    echo "Why the run failed, as xcodebuild tells it:"
    sed -n '/^Failing tests:/,/^\*\* TEST/p; /^Testing failed:/,/^\*\* TEST/p' "$LOG" | head -n 60
fi
exit "$STATUS"
