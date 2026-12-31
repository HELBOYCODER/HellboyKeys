#!/bin/sh
# MainActivity offline ASR sample test buttons
D=/workspace/work/hellboykeys-android/logs
$ADB logcat -c
$ADB shell am force-stop ir.hellboykeys.keyboard
$ADB shell am start -n ir.hellboykeys.keyboard/.MainActivity
sleep 4
$ADB shell input swipe 360 1000 360 350 400
sleep 1.5
$ADB shell input tap 560 947
i=0
while [ $i -lt 45 ]; do
  if $ADB logcat -d | grep -q "ASR_SAMPLE_FA="; then break; fi
  sleep 1
  i=$((i+1))
done
sleep 1
$ADB exec-out screencap -p > $D/t10_asr_fa.png
$ADB shell input tap 330 947
i=0
while [ $i -lt 30 ]; do
  if $ADB logcat -d | grep -q "ASR_SAMPLE_EN="; then break; fi
  sleep 1
  i=$((i+1))
done
sleep 1
$ADB exec-out screencap -p > $D/t10_asr_en.png
$ADB logcat -d | grep -E "HellboyTest|HellboyKeys|AndroidRuntime" | tail -30
