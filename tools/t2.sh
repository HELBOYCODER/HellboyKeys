#!/bin/sh
$ADB install -r /workspace/projects/hellboykeys-android/build/HellboyKeys-debug.apk
$ADB shell am force-stop ir.hellboykeys.keyboard
$ADB shell am start -n ir.hellboykeys.keyboard/.MainActivity
sleep 4
$ADB shell input tap 360 640
sleep 3
$ADB exec-out screencap -p > /workspace/work/hellboykeys-android/logs/t2_tap.png
$ADB shell dumpsys input_method | head -20
