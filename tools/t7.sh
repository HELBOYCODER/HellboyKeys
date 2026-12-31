#!/bin/sh
# Voice test through the keyboard UI (Persian, debug sample, dark theme) + benchmark
D=/workspace/work/hellboykeys-android/logs
$ADB install -r /workspace/projects/hellboykeys-android/build/HellboyKeys-debug.apk
$ADB logcat -c
$ADB shell pm grant ir.hellboykeys.keyboard android.permission.RECORD_AUDIO
$ADB shell am force-stop ir.hellboykeys.keyboard
$ADB shell am start -n ir.hellboykeys.keyboard/.PlaygroundActivity --es lang fa --es theme dark --es debugvoice on
sleep 4
echo "== tap microphone"
$ADB shell input tap 676 1256
sleep 1
$ADB exec-out screencap -p > $D/t7_after_mic.png
i=0
while [ $i -lt 25 ]; do
  if $ADB logcat -d | grep -q "ASR_RESULT"; then break; fi
  if $ADB logcat -d | grep -q "voice listening"; then break; fi
  sleep 1
  i=$((i+1))
done
sleep 1
$ADB exec-out screencap -p > $D/t7_listening.png
if $ADB logcat -d | grep -q "ASR_RESULT"; then
  echo "ASR already finished in hold mode"
else
  echo "== tap Stop button (tap mode)"
  $ADB shell input tap 474 1197
fi
i=0
while [ $i -lt 25 ]; do
  if $ADB logcat -d | grep -q -E "ASR_RESULT|voice error"; then break; fi
  sleep 1
  i=$((i+1))
done
sleep 1
$ADB exec-out screencap -p > $D/t7_result.png
echo "== benchmark button"
$ADB shell input tap 431 93
sleep 2
$ADB logcat -d | grep -E "HellboyTest|HellboyKeys|AndroidRuntime" | tail -40
