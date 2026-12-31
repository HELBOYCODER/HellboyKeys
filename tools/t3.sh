#!/bin/sh
$ADB shell am force-stop ir.hellboykeys.keyboard
$ADB shell am start -n ir.hellboykeys.keyboard/.MainActivity
sleep 4
echo "--- tap edittext"
$ADB shell input tap 360 640
sleep 2
$ADB exec-out screencap -p > /workspace/work/hellboykeys-android/logs/t3_a.png
echo "--- type text"
$ADB shell input text hello
sleep 2
$ADB exec-out screencap -p > /workspace/work/hellboykeys-android/logs/t3_b.png
echo "--- tap show keyboard button (383,818)"
$ADB shell input tap 383 818
sleep 3
$ADB exec-out screencap -p > /workspace/work/hellboykeys-android/logs/t3_c.png
$ADB shell dumpsys input_method
$ADB logcat -d | grep -E "HellboyTest|HellboyKeys" | tail -20
