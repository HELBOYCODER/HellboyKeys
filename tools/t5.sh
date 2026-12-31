#!/bin/sh
# English typing flow on the Playground (light theme)
D=/workspace/work/hellboykeys-android/logs
$ADB install -r /workspace/projects/hellboykeys-android/build/HellboyKeys-debug.apk
$ADB logcat -c
$ADB shell am force-stop ir.hellboykeys.keyboard
$ADB shell am start -n ir.hellboykeys.keyboard/.PlaygroundActivity --es lang en --es theme light
sleep 4
echo "== type hello (auto-cap H)"
$ADB shell input tap 432 973
$ADB shell input tap 180 870
$ADB shell input tap 648 973
$ADB shell input tap 648 973
$ADB shell input tap 612 870
sleep 1
$ADB exec-out screencap -p > $D/t5_a_hello.png
echo "== space + world"
$ADB shell input tap 363 1181
$ADB shell input tap 108 870
$ADB shell input tap 612 870
$ADB shell input tap 252 870
$ADB shell input tap 648 973
$ADB shell input tap 216 973
sleep 1
$ADB exec-out screencap -p > $D/t5_b_world.png
echo "== double space -> period"
$ADB shell input tap 363 1181
$ADB shell input tap 363 1181
sleep 1
echo "== shift once then a -> A"
$ADB shell input tap 47 1077
sleep 0.4
$ADB shell input tap 72 973
sleep 1
$ADB exec-out screencap -p > $D/t5_c_shift.png
echo "== backspace twice"
$ADB shell input tap 673 1077
$ADB shell input tap 673 1077
sleep 1
$ADB logcat -d | grep -E "HellboyTest|HellboyKeys" | tail -40
