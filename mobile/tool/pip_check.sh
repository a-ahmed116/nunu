#!/usr/bin/env bash
set -eu

serial="${1:?emulator serial}"
here="$(cd "$(dirname "$0")" && pwd)"
mobile="$(cd "$here/.." && pwd)"
root="$(cd "$mobile/.." && pwd)"
out="$root/.agents/gate-a"
lock="$root/.agents/bridge/build.lock"
helper_script="$root/.agents/bridge/auto_permissions.sh"
window_py="$here/pip_window.py"
adb=(adb -s "$serial")
pkg="dev.amrdarwish.nunu"
activity="$pkg/.MainActivity"

mkdir -p "$out"

exec 9>"$lock"
flock 9
bash "$helper_script" 9>&- &
helper=$!
trap 'kill "$helper" 2>/dev/null' EXIT

name="$("${adb[@]}" emu avd name | head -1 | tr -d '\r')"
if [ "$name" != "Nunu_API_35" ]; then
  echo "refusing $serial avd=$name"
  exit 1
fi

"${adb[@]}" wait-for-device

dump_ui() {
  "${adb[@]}" shell rm -f /sdcard/nunu_ui.xml >/dev/null
  timeout 12 "${adb[@]}" shell uiautomator dump /sdcard/nunu_ui.xml >/dev/null || return 1
  "${adb[@]}" shell test -f /sdcard/nunu_ui.xml || return 1
  timeout 8 "${adb[@]}" shell cat /sdcard/nunu_ui.xml
}

dismiss_anr() {
  dump="$1"
  if ! printf '%s' "$dump" | grep -q "System UI isn't responding"; then
    return 1
  fi
  point="$(printf '%s' "$dump" | python3 -c '
import re,sys
x=sys.stdin.read()
m=re.search(r"aerr_wait\"[^>]*bounds=\"\[(\d+),(\d+)\]\[(\d+),(\d+)\]",x)
if not m:
    m=re.search(r"text=\"Wait\"[^>]*bounds=\"\[(\d+),(\d+)\]\[(\d+),(\d+)\]",x)
if m:
    a=list(map(int,m.groups()))
    print((a[0]+a[2])//2,(a[1]+a[3])//2)
')"
  if [ -n "$point" ]; then
    "${adb[@]}" shell input tap $point
  fi
  sleep 2
  return 0
}

dump_state() {
  "${adb[@]}" shell dumpsys activity activities > "$out/pip_dumpsys.txt"
  "${adb[@]}" shell dumpsys window windows > "$out/pip_windows.txt"
}

is_pinned() {
  dump_state
  python3 "$window_py" pinned "$out/pip_dumpsys.txt" "$pkg"
}

read_bounds() {
  dump_state
  size="$("${adb[@]}" shell wm size | tr -d '\r')"
  python3 "$window_py" bounds "$out/pip_dumpsys.txt" "$out/pip_windows.txt" "$pkg" "$size"
}

cd "$mobile"
timeout 600 flutter build apk --debug --target-platform android-x64 --dart-define=NUNU_AUTOLOOP=true --dart-define=NUNU_DIAGNOSTICS=true
"${adb[@]}" install -r "$mobile/build/app/outputs/flutter-apk/app-debug.apk"
"${adb[@]}" shell am force-stop "$pkg"
"${adb[@]}" shell am start -n "$activity"

live=0
for _ in $(seq 1 30); do
  dump="$(dump_ui || true)"
  if dismiss_anr "$dump"; then
    continue
  fi
  if printf '%s' "$dump" | grep -q 'Link state: live'; then
    live=1
    break
  fi
  sleep 4
done
if [ "$live" -ne 1 ]; then
  echo "session did not become live"
  "${adb[@]}" exec-out screencap -p > "$out/pip_not_live.png"
  exit 1
fi

"${adb[@]}" shell input keyevent KEYCODE_HOME
home_ms="$(date +%s%3N)"

pinned=0
for _ in $(seq 1 5); do
  if is_pinned; then
    pinned=1
    break
  fi
  sleep 1
done
if [ "$pinned" -ne 1 ]; then
  echo "task is not pinned within 5 s"
  "${adb[@]}" exec-out screencap -p > "$out/pip_not_pinned.png"
  exit 1
fi
echo "mode=pinned"

bounds=""
for _ in $(seq 1 20); do
  if bounds="$(read_bounds)"; then
    break
  fi
  bounds=""
  sleep 1
done
now_ms="$(date +%s%3N)"
echo "time to small frame: $((now_ms - home_ms))ms"
if [ -z "$bounds" ]; then
  echo "small window frame not found"
  "${adb[@]}" exec-out screencap -p > "$out/pip_not_pinned.png"
  exit 1
fi
echo "pinned bounds: $bounds"

rim=""
for _ in $(seq 1 20); do
  "${adb[@]}" exec-out screencap -p > "$out/pip_1.png"
  if bounds="$(read_bounds)" && rim="$(python3 "$window_py" ready "$out/pip_1.png" $bounds)"; then
    break
  fi
  rim=""
  sleep 1
done
if [ -z "$rim" ]; then
  echo "pinned window has no video or rim"
  exit 1
fi
echo "rim: $rim"

sleep 2
"${adb[@]}" exec-out screencap -p > "$out/pip_2.png"
bounds="$(read_bounds)"
python3 "$window_py" changed "$out/pip_1.png" "$out/pip_2.png" "$out/pip_1_crop.png" "$out/pip_2_crop.png" $bounds

next=""
for _ in $(seq 1 12); do
  sleep 1
  "${adb[@]}" exec-out screencap -p > "$out/pip_rim.png"
  bounds="$(read_bounds)"
  if next="$(python3 "$window_py" rim "$out/pip_rim.png" $bounds)"; then
    if [ "$next" != "$rim" ]; then
      break
    fi
  fi
  next=""
done
if [ -z "$next" ] || [ "$next" = "$rim" ]; then
  echo "rim colour did not change"
  exit 1
fi
echo "rim changed: $rim -> $next"
python3 "$window_py" crop "$out/pip_rim.png" "$out/pip_rim_crop.png" $bounds

"${adb[@]}" shell am start -n "$activity"
sleep 2
dump=""
for _ in $(seq 1 15); do
  dump="$(dump_ui || true)"
  if dismiss_anr "$dump"; then
    continue
  fi
  if printf '%s' "$dump" | grep -q 'Link state: live'; then
    break
  fi
  sleep 2
done
printf '%s\n' "$dump" > "$out/after_reopen.xml"
if ! printf '%s' "$dump" | grep -q 'Link state: live'; then
  echo "app is not live after reopen"
  exit 1
fi

echo "pip_check passed"
echo "screenshots:"
echo "$out/pip_1.png"
echo "$out/pip_2.png"
echo "$out/pip_rim.png"
