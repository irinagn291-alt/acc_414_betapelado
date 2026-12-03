#!/bin/bash
set -euo pipefail
: "${GF_SIMULATOR_UDID:?Run this script through the factory simulator pool}"
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
script="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
cd "$(dirname "$script")/.."
label="$1"
shift
recording=false
if [ "${1:-}" = "--record" ]; then recording=true; shift; fi
tests=("$@")
if "$recording" && [[ "$label" = captain-iphone* ]] && [[ "${GF_BETAPELADO_TARGET_ONLY:-0}" = 0 ]]; then
  tests+=(-only-testing:NiloChecks/nChecks/test20AppNameInNotification -only-testing:NiloChecks/nChecks/test21Tier1LanguageSelection)
fi
evidence="$PWD/QA/betapelado/$label-$(date -u +%Y%m%dT%H%M%SZ)"
mkdir -p "$evidence"
xcrun simctl boot "$GF_SIMULATOR_UDID" >"$evidence/boot.log" 2>&1 || true
xcrun simctl bootstatus "$GF_SIMULATOR_UDID" -b >>"$evidence/boot.log" 2>&1
xcrun simctl status_bar "$GF_SIMULATOR_UDID" override --time '9:41' --dataNetwork wifi --wifiMode active --wifiBars 3 --batteryState charged --batteryLevel 100
# The coordinator requested these additional captures on the same owned iPhone.
if [[ "$label" = captain-iphone-board* ]] && [ -f /tmp/gf-home-now.py ]; then
  SIMCTL_CHILD_GF_QA_SILENT=1 SIMCTL_CHILD_WINQUIZ_QA_SILENT=1 python3 /tmp/gf-home-now.py >"$evidence/shared-home-captures.log" 2>&1 || true
fi
build_flags=(-project PeladaPitch.xcodeproj -scheme PeladaPitch -configuration Chalk
  -derivedDataPath Artifacts/BetapeladoQA -destination "id=$GF_SIMULATOR_UDID"
  -jobs 2 -parallel-testing-enabled NO
  CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- PELADA_CLOUD_PROVISIONED=NO ARCHS=arm64
  'OTHER_SWIFT_FLAGS=$(inherited) -j2')
status=0
if [ "${GF_BETAPELADO_NO_BUILD:-0}" != 1 ]; then
  xcodebuild "${build_flags[@]}" build-for-testing >"$evidence/build.log" 2>&1 || status=$?
fi
record_pid=""
if [ "$status" -eq 0 ]; then
  if "$recording"; then
    python3 -c 'import time; print(time.time())' >"$evidence/recording-start.txt"
    xcrun simctl io "$GF_SIMULATOR_UDID" recordVideo --codec=h264 --force "$evidence/interaction.mp4" >"$evidence/recording.log" 2>&1 &
    record_pid="$!"
  fi
  # The selected UI tests pass -qa-silent before their first app launch.
  xcodebuild "${build_flags[@]}" -test-timeouts-enabled YES -default-test-execution-time-allowance 120 \
    -maximum-test-execution-time-allowance 180 -resultBundlePath "$evidence/Flow.xcresult" \
    "${tests[@]}" test-without-building >"$evidence/test.log" 2>&1 || status=$?
fi
if [ -n "$record_pid" ]; then
  kill -INT "$record_pid" 2>/dev/null || true
  for ((attempt=0; attempt<25; attempt++)); do
    if ! kill -0 "$record_pid" 2>/dev/null; then break; fi
    sleep 0.2
  done
  kill -TERM "$record_pid" 2>/dev/null || true
  wait "$record_pid" || true
fi
if [[ "$label" = captain-* ]] && [ -d "Artifacts/BetapeladoQA/Build/Products/Chalk-iphonesimulator/Pelada Manager.app" ]; then
  python3 QA/verify_name.py "Artifacts/BetapeladoQA/Build/Products/Chalk-iphonesimulator/Pelada Manager.app" >"$evidence/visible-name.log" 2>&1 || status=1
fi
if [ -d "$evidence/Flow.xcresult" ]; then
  xcrun xcresulttool get test-results summary --path "$evidence/Flow.xcresult" >"$evidence/summary.json" 2>/dev/null || true
  xcrun xcresulttool export attachments --path "$evidence/Flow.xcresult" --output-path "$evidence/Attachments" >/dev/null 2>&1 || true
fi
app_data=$(xcrun simctl get_app_container "$GF_SIMULATOR_UDID" com.peladamanager.app data 2>/dev/null || true)
if [ -n "$app_data" ]; then
  csv=$(find "$app_data/tmp" -type f -name Betapelado-standings.csv -print -quit 2>/dev/null || true)
  if [ -n "$csv" ]; then cp "$csv" "$evidence/Betapelado-standings.csv"; fi
fi
printf 'QA evidence %s (exit %s)\n' "$evidence" "$status"
if [ "$status" -ne 0 ] && [ "${GF_BETAPELADO_QA_RETRY:-0}" = 0 ]; then
  # Allow one corrected test run in this same lease after evidence has been saved.
  for ((attempt=0; attempt<70; attempt++)); do
    if [ -f "$evidence/retry.request" ]; then
      if "$recording"; then set -- --record "$@"; fi
      GF_BETAPELADO_QA_RETRY=1 bash "$script" "$label-retry" "$@"
      exit $?
    fi
    sleep 1
  done
fi
exit "$status"
