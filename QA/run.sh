#!/bin/bash
set -uo pipefail
: "${GF_SIMULATOR_UDID:?Run this entire script through the factory simulator pool}"
project_dir="$(cd "$(dirname "$0")/.." && pwd)"
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
label="${1:-iphone}"
run_dir="$project_dir/QA/${label}-$(date -u +%Y%m%dT%H%M%SZ)"
mkdir -p "$run_dir"
cd "$project_dir"
xcrun simctl boot "$GF_SIMULATOR_UDID" > "$run_dir/boot.log" 2>&1 || true
xcrun simctl bootstatus "$GF_SIMULATOR_UDID" -b >> "$run_dir/boot.log" 2>&1
xcrun simctl status_bar "$GF_SIMULATOR_UDID" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 --batteryState charged --batteryLevel 100
xcodebuild -project PeladaPitch.xcodeproj -scheme PeladaPitch -configuration Chalk -derivedDataPath Artifacts/BuildCheck -destination "id=$GF_SIMULATOR_UDID" -parallel-testing-enabled NO -resultBundlePath "$run_dir/Flow.xcresult" CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- PELADA_CLOUD_PROVISIONED=NO ARCHS=arm64 test-without-building > "$run_dir/test.log" 2>&1
qa_exit=$?
xcrun simctl io "$GF_SIMULATOR_UDID" screenshot "$run_dir/final-screen.png" > "$run_dir/capture.log" 2>&1 || true
app_data="$(xcrun simctl get_app_container "$GF_SIMULATOR_UDID" com.peladamanager.app data 2>/dev/null)"
if [ -n "$app_data" ] && [ -f "$app_data/Library/Application Support/LumePitch/teambook.json" ]; then
 cp "$app_data/Library/Application Support/LumePitch/teambook.json" "$run_dir/persisted-teambook.json"
fi
xcrun xcresulttool export attachments --path "$run_dir/Flow.xcresult" --output-path "$run_dir/Attachments" > "$run_dir/attachments.log" 2>&1 || true
xcrun xcresulttool get test-results summary --path "$run_dir/Flow.xcresult" > "$run_dir/summary.json" 2>"$run_dir/summary-error.log" || true
group_data="$(xcrun simctl get_app_container "$GF_SIMULATOR_UDID" com.peladamanager.app group.com.peladamanager.app 2>/dev/null)"
if [ -n "$group_data" ]; then
 printf 'App Group container available\n' > "$run_dir/widget-sharing.txt"
 if [ -f "$group_data/Library/Preferences/group.com.peladamanager.app.plist" ]; then
  cp "$group_data/Library/Preferences/group.com.peladamanager.app.plist" "$run_dir/widget-cache.plist"
 fi
fi
if [ -n "$app_data" ]; then
 for item in previous.json Betapelado-export.json; do
  if [ -f "$app_data/Library/Application Support/LumePitch/$item" ]; then printf '%s remains\n' "$item" >> "$run_dir/local-copies.txt"; fi
 done
fi
printf '%s\n' "$qa_exit" > "$run_dir/exit-code.txt"
printf 'QA results: %s (exit %s)\n' "$run_dir" "$qa_exit"
if [ "$qa_exit" -ne 0 ] && [ "${GF_PELADA_QA_RETRY:-0}" != 1 ]; then
 # Keep the same owned pool lease briefly for one corrected test bundle.
 # All evidence above is already outside the disposable simulator.
 touch "$run_dir/awaiting-correction"
 for ((attempt=0;attempt<120;attempt++)); do
  if [ -f "$run_dir/retry.request" ]; then
   GF_PELADA_QA_RETRY=1 bash "$0" "$label-corrected"
   exit $?
  fi
  sleep 1
 done
fi
exit "$qa_exit"
