#!/bin/sh
# Alternate selection fix + MainActivity scroll probe
D=/workspace/work/hellboykeys-android/logs
$ADB install -r /workspace/projects/hellboykeys-android/build/HellboyKeys-debug.apk
$ADB logcat -c
$ADB shell am force-stop ir.hellboykeys.keyboard
$ADB shell am start -n ir.hellboykeys.keyboard/.PlaygroundActivity --es lang fa --es theme light
sleep 4
echo "== hold ا and slide right -> should commit آ"
$ADB shell input swipe 360 973 430 973 1000
sleep 0.6
echo "== hold ک without slide -> should commit ک"
$ADB shell input swipe 622 973 622 973 1000
sleep 0.6
echo "== capture alternate popup mid-hold (ا)"
($ADB shell input swipe 360 973 360 973 900 &)
sleep 0.5
$ADB exec-out screencap -p > $D/t9_alt_popup.png
sleep 0.8
$ADB logcat -d | grep -E "HellboyTest" | tail -15
echo "== MainActivity scroll probe"
$ADB shell am force-stop ir.hellboykeys.keyboard
$ADB shell am start -n ir.hellboykeys.keyboard/.MainActivity
sleep 4
$ADB shell input swipe 360 1000 360 350 400
sleep 1.5
$ADB exec-out screencap -p > $D/t9_main_scrolled.png
