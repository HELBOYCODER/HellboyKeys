#!/bin/sh
# Runs a tiny adb test script against TinyDroid (starts the emulator for the session, kills it at the end).
# usage: tools/td.sh <script.sh>
. /workspace/tools/android-env.sh
ROOT=/workspace/projects/hellboykeys-android
SCRIPT="$1"
LOG="$ROOT/build/tinydroid.log"
/workspace/tools/tinydroid/tinydroid-linux-x86_64/tinydroid --serve 8089 --adb --no-stats --net > "$LOG" 2>&1 &
TP=$!
trap 'kill $TP 2>/dev/null' EXIT
adb start-server >/dev/null 2>&1
i=0
while [ $i -lt 80 ]; do
  if adb devices | grep -q "emulator-5554[[:space:]]*device"; then break; fi
  sleep 0.5
  i=$((i+1))
done
export ADB="adb -s emulator-5554"
sh "$SCRIPT"
RC=$?
kill $TP 2>/dev/null
wait $TP 2>/dev/null
exit $RC
