#!/bin/sh
# Pages, emoji, suggestions, language switch, Persian typing, popups (light theme)
D=/workspace/work/hellboykeys-android/logs
$ADB install -r /workspace/projects/hellboykeys-android/build/HellboyKeys-debug.apk
$ADB logcat -c
$ADB shell am force-stop ir.hellboykeys.keyboard
$ADB shell am start -n ir.hellboykeys.keyboard/.PlaygroundActivity --es lang en --es theme light
sleep 4
echo "== numbers page"
$ADB shell input tap 49 1181
sleep 1
$ADB exec-out screencap -p > $D/t6_numbers.png
$ADB shell input tap 324 870
sleep 0.4
echo "== symbols page"
$ADB shell input tap 47 1077
sleep 1
$ADB exec-out screencap -p > $D/t6_symbols.png
$ADB shell input tap 47 1077
$ADB shell input tap 396 870
echo "== back to letters, emoji page"
$ADB shell input tap 87 1181
sleep 0.8
$ADB shell input tap 148 1181
sleep 1
$ADB exec-out screencap -p > $D/t6_emoji.png
$ADB shell input tap 65 867
sleep 0.5
$ADB shell input tap 49 1181
sleep 0.8
echo "== suggestions: type wor"
$ADB shell input tap 108 870
$ADB shell input tap 612 870
$ADB shell input tap 252 870
sleep 1
$ADB exec-out screencap -p > $D/t6_sugg.png
$ADB shell input tap 120 780
sleep 1
$ADB exec-out screencap -p > $D/t6_sugg_picked.png
echo "== language switch (globe)"
$ADB shell input tap 44 1256
sleep 0.25
$ADB exec-out screencap -p > $D/t6_flash.png
sleep 2
echo "== type Persian: سلام"
$ADB shell input tap 98 973
$ADB shell input tap 295 973
$ADB shell input tap 360 973
$ADB shell input tap 557 973
sleep 1
$ADB exec-out screencap -p > $D/t6_fa_typed.png
echo "== long press on ا (alternates popup)"
($ADB shell input swipe 360 973 360 973 900 &)
sleep 0.5
$ADB exec-out screencap -p > $D/t6_alt_popup.png
sleep 0.8
echo "== Persian numbers page"
$ADB shell input tap 49 1181
sleep 1
$ADB exec-out screencap -p > $D/t6_fa_numbers.png
$ADB shell input tap 87 1181
sleep 0.8
echo "== switch back to English, hold e for key popup"
$ADB shell input tap 44 1256
sleep 1.5
($ADB shell input swipe 180 870 180 870 900 &)
sleep 0.5
$ADB exec-out screencap -p > $D/t6_key_popup.png
sleep 0.8
$ADB logcat -d | grep -E "HellboyTest|HellboyKeys|AndroidRuntime" | tail -60
