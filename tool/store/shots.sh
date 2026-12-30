#!/usr/bin/env bash
# Raw store screenshots into store/raw/<device>/<de|en>/, one per page.
#
#   tool/store/shots.sh ios       builds, takes iPhone and iPad on simulators of its own
#   tool/store/shots.sh android   the same for phone and tablet on a running emulator;
#                                 emulator -avd <name> -read-only leaves it untouched
#
# The pages show live data, so take them in the daytime: shops are open and the
# weather has no night in it. Look at every picture, then tool/store/render.py.
# ONLY="iphone" (ipad, phone, tablet) and LANGS="de" narrow a run down.
# ROUTES="karte:/karte?thema=ausfluege" takes only these pages.
# The waste page needs a district: DISTRICT and the reminder are preset.
set -euo pipefail
cd "$(dirname "$0")/../.."

PAGES=(start:/ abfall:/abfall karte:/karte?thema=ausfluege termine:/termine wetter:/wetter essen:/essen)
[ -z "${ROUTES:-}" ] || read -ra PAGES <<<"$ROUTES"
LANGS=${LANGS:-de en}
DISTRICT=${DISTRICT:-1}
WAIT=${WAIT:-9} # the map and the feeds need a moment
DEFINE="--dart-define=APP_VERSION=$(sed -n 's/^version: *\([0-9.]*\).*/\1/p' pubspec.yaml)"

ios_device() ( # name, device type, folder; a subshell, so both can run at once
  local id lang page
  id=$(xcrun simctl create "$1" "$2")
  trap 'xcrun simctl delete "'"$id"'" 2>/dev/null || true' EXIT
  xcrun simctl boot "$id" && xcrun simctl bootstatus "$id" >/dev/null
  xcrun simctl ui "$id" appearance light
  for lang in $LANGS; do
    mkdir -p "store/raw/$3/$lang"
    # The iPad shows the date in its status bar, in the language of the system.
    xcrun simctl spawn "$id" defaults write -g AppleLanguages -array "$lang"
    xcrun simctl spawn "$id" defaults write -g AppleLocale "${lang}_DE"
    xcrun simctl shutdown "$id" && xcrun simctl boot "$id"
    xcrun simctl bootstatus "$id" >/dev/null
    xcrun simctl status_bar "$id" override --time 09:41 --batteryState discharging \
      --batteryLevel 100 --wifiBars 3 --cellularMode active --cellularBars 4
    # Only now: installed before the restart, the map stays without its ground.
    xcrun simctl install "$id" build/ios/iphonesimulator/Runner.app
    xcrun simctl spawn "$id" defaults write de.kalkarit.kompakt waste.district -string "$DISTRICT"
    xcrun simctl spawn "$id" defaults write de.kalkarit.kompakt waste.reminder -bool true
    # A fresh system is slow: load the feeds and the map once before it counts.
    for page in "/" "/karte?thema=ausfluege"; do
      xcrun simctl launch --terminate-running-process "$id" de.kalkarit.kompakt "--route=$page" >/dev/null
      sleep 20
    done
    for page in "${PAGES[@]}"; do
      xcrun simctl launch --terminate-running-process "$id" de.kalkarit.kompakt \
        "--route=${page#*:}" -AppleLanguages "($lang)" -AppleLocale "${lang}_DE" >/dev/null
      sleep "$WAIT"
      xcrun simctl io "$id" screenshot "store/raw/$3/$lang/${page%%:*}.png" 2>/dev/null
      echo "$3 $lang ${page%%:*}"
    done
  done
)

# The preferences of the app as the Android plugin keeps them (a DataStore,
# protobuf: one entry per key).
android_prefs() {
  python3 - "$DISTRICT" <<'PY'
import sys
def field(n, b): return bytes([n << 3 | 2, len(b)]) + b
def entry(k, v): return field(1, field(1, k.encode()) + field(2, v))
sys.stdout.buffer.write(
    entry("waste.district", field(5, sys.argv[1].encode()))
    + entry("waste.reminder", bytes([1 << 3, 1])))
PY
}


demo() { adb shell am broadcast -a com.android.systemui.demo -e command "$@" >/dev/null; }

android_status_bar() { # again after each change of size, which restarts it
  demo enter; demo clock -e hhmm 0941; demo notifications -e visible false
  adb shell cmd notification list | tr -d '\r' | while read -r note; do
    adb shell "cmd notification snooze --for 3600000 '$note'" </dev/null >/dev/null
  done
  demo battery -e level 100 -e plugged false
  demo network -e mobile hide
}

android_device() { # folder, size, density
  local lang page app=de.kalkarit.kompakt store=files/datastore/FlutterSharedPreferences.preferences_pb
  # The phone keeps its own size: with a set one the status bar loses its height.
  if [ -n "${2:-}" ]; then adb shell wm size "$2" && adb shell wm density "$3" && sleep 4; fi
  android_status_bar
  adb shell pm clear $app >/dev/null
  android_prefs | adb shell "run-as $app sh -c 'mkdir -p files/datastore && cat > $store'"
  for lang in $LANGS; do
    mkdir -p "store/raw/$1/$lang"
    adb shell cmd locale set-app-locales $app --locales "$lang-DE" >/dev/null
    for page in "${PAGES[@]}"; do
      adb shell am force-stop $app
      adb shell "am start -n $app/.MainActivity --es route '${page#*:}'" >/dev/null
      sleep "$WAIT"
      adb exec-out screencap -p >"store/raw/$1/$lang/${page%%:*}.png"
      echo "$1 $lang ${page%%:*}"
    done
  done
}

case "${1:-}" in
  ios)
    flutter build ios --simulator --debug "$DEFINE" | tail -1
    jobs=()
    for kind in ${ONLY:-iphone ipad}; do
      case $kind in
        iphone) ios_device "Kompakt shots iPhone" "iPhone 17 Pro Max" iphone & ;;
        ipad) ios_device "Kompakt shots iPad" "iPad Pro 13-inch (M5)" ipad & ;;
      esac
      jobs+=($!)
    done
    for job in "${jobs[@]}"; do wait "$job"; done # fails when one of them failed
    ;;
  android)
    # Clears the data of the app and changes the screen: never on a real phone.
    [ "$(adb shell getprop ro.boot.qemu | tr -d '\r')" = 1 ] || { echo "not an emulator (ANDROID_SERIAL?)"; exit 1; }
    flutter build apk --debug "$DEFINE" | tail -1
    adb uninstall de.kalkarit.kompakt >/dev/null || true # signed for the store
    adb install -r build/app/outputs/flutter-apk/app-debug.apk >/dev/null
    adb shell pm grant de.kalkarit.kompakt android.permission.POST_NOTIFICATIONS || true
    adb shell cmd uimode night no >/dev/null
    adb shell settings put global sysui_demo_allowed 1
    for kind in ${ONLY:-phone tablet}; do
      case $kind in
        phone) android_device android-phone ;;
        tablet) android_device android-tablet 1600x2560 320 ;;
      esac
    done
    demo exit; adb shell wm size reset; adb shell wm density reset
    ;;
  *) sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
