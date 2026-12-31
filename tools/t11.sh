#!/bin/sh
# Final showcase screenshots (all states) on TinyDroid
D=/workspace/work/hellboykeys-android/logs
F=$D/final
mkdir -p $F
$ADB install -r /workspace/projects/hellboykeys-android/build/HellboyKeys-debug.apk
$ADB shell pm grant ir.hellboykeys.keyboard android.permission.RECORD_AUDIO

shot() { $ADB exec-out screencap -p > "$F/$1.png"; }
launch() {
  $ADB shell am force-stop ir.hellboykeys.keyboard
  $ADB shell am start -n ir.hellboykeys.keyboard/.PlaygroundActivity "$@" >/dev/null
  sleep 3
}

echo "1) EN light typed"
$ADB logcat -c
launch --es lang en --es theme light
$ADB shell input tap 432 973
$ADB shell input tap 180 870
$ADB shell input tap 648 973
$ADB shell input tap 648 973
$ADB shell input tap 612 870
$ADB shell input tap 363 1181
$ADB shell input tap 108 870
$ADB shell input tap 612 870
$ADB shell input tap 252 870
$ADB shell input tap 648 973
$ADB shell input tap 216 973
sleep 1
shot 01_en_light_typed
$ADB shell input tap 431 93
sleep 1.5
shot 02_bench

echo "2) EN dark"
launch --es lang en --es theme dark --es "text" "Hello world"
shot 03_en_dark

echo "3) FA light"
launch --es lang fa --es theme light --es "text" "سلام دنیا"
shot 04_fa_light

echo "4) FA dark"
launch --es lang fa --es theme dark --es "text" "می‌خواهم بنویسم"
shot 05_fa_dark

echo "5) numbers + symbols + emoji (EN light)"
launch --es lang en --es theme light
$ADB shell input tap 49 1181
sleep 0.8
shot 06_numbers
$ADB shell input tap 47 1077
sleep 0.8
shot 07_symbols
$ADB shell input tap 87 1181
sleep 0.6
$ADB shell input tap 148 1181
sleep 0.8
shot 08_emoji

echo "6) key popup (hold t)"
launch --es lang en --es theme light
($ADB shell input swipe 324 870 324 870 900 &)
sleep 0.5
shot 09_en_key_popup
sleep 0.8

echo "7) alternate popup (hold ا)"
launch --es lang fa --es theme light
($ADB shell input swipe 360 973 360 973 900 &)
sleep 0.5
shot 10_fa_alt_popup
sleep 0.8

echo "8) voice tap mode (dark FA)"
$ADB logcat -c
launch --es lang fa --es theme dark --es debugvoice on
$ADB shell input swipe 676 1256 676 1256 90
i=0
while [ $i -lt 20 ]; do
  if $ADB logcat -d | grep -q -E "voice listening|ASR_RESULT"; then break; fi
  sleep 1
  i=$((i+1))
done
sleep 0.8
shot 11_voice_listening
if ! $ADB logcat -d | grep -q "ASR_RESULT"; then
  $ADB shell input tap 474 1197
fi
i=0
while [ $i -lt 25 ]; do
  if $ADB logcat -d | grep -q -E "ASR_RESULT|voice error"; then break; fi
  sleep 1
  i=$((i+1))
done
sleep 1
shot 12_voice_result

echo "9) FA suggestions RTL + tap"
$ADB logcat -c
launch --es lang fa --es theme light --es "text" "سلام"
shot 13_fa_suggest
$ADB shell input tap 600 780
sleep 0.8
shot 14_fa_suggest_picked

echo "---- logs"
$ADB logcat -d | grep -E "HellboyTest|HellboyKeys|AndroidRuntime" | tail -30
ls -la $F
