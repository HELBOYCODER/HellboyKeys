#!/bin/sh
# Voice hold-to-talk (English, light) + listening overlay screenshot + Persian alternates/ZWNJ
D=/workspace/work/hellboykeys-android/logs
$ADB install -r /workspace/projects/hellboykeys-android/build/HellboyKeys-debug.apk
$ADB logcat -c
$ADB shell pm grant ir.hellboykeys.keyboard android.permission.RECORD_AUDIO
$ADB shell am force-stop ir.hellboykeys.keyboard
$ADB shell am start -n ir.hellboykeys.keyboard/.PlaygroundActivity --es lang en --es theme light --es debugvoice on
sleep 4
echo "== first mic tap: loads English model (may extract on first run) and transcribes"
$ADB shell input tap 676 1256
i=0
while [ $i -lt 45 ]; do
  if $ADB logcat -d | grep -q "ASR_RESULT"; then break; fi
  sleep 1
  i=$((i+1))
done
echo "waited $i"
sleep 1
$ADB exec-out screencap -p > $D/t8_en_result1.png
echo "== hold-to-talk recording (model cached in memory)"
$ADB logcat -c
($ADB shell input swipe 676 1256 676 1256 4200 &)
sleep 2.2
$ADB exec-out screencap -p > $D/t8_en_listening.png
sleep 4
i=0
while [ $i -lt 20 ]; do
  if $ADB logcat -d | grep -q "ASR_RESULT"; then break; fi
  sleep 1
  i=$((i+1))
done
sleep 1
$ADB exec-out screencap -p > $D/t8_en_result2.png
$ADB logcat -d | grep -E "HellboyTest|HellboyKeys" | tail -25
echo "== Persian alternates & ZWNJ"
$ADB logcat -c
$ADB shell am force-stop ir.hellboykeys.keyboard
$ADB shell am start -n ir.hellboykeys.keyboard/.PlaygroundActivity --es lang fa --es theme light
sleep 4
echo "-- long press on ا and slide right to آ"
$ADB shell input swipe 360 973 425 973 1000
sleep 0.6
echo "-- long press on ک without sliding -> ک"
$ADB shell input swipe 622 973 622 973 1000
sleep 0.6
echo "-- long press on space -> ZWNJ"
$ADB shell input swipe 363 1181 363 1181 1000
sleep 0.6
echo "-- type ب after ZWNJ to see joining"
$ADB shell input tap 229 973
sleep 0.6
$ADB exec-out screencap -p > $D/t8_fa_zwnj.png
$ADB logcat -d | grep -E "HellboyTest" | tail -25
