#!/bin/sh
$ADB install -r /workspace/projects/hellboykeys-android/build/HellboyKeys-debug.apk
$ADB shell am force-stop ir.hellboykeys.keyboard
$ADB shell am start -n ir.hellboykeys.keyboard/.PlaygroundActivity --es lang en --es theme light
sleep 5
$ADB exec-out screencap -p > /workspace/work/hellboykeys-android/logs/t4_en_light.png
$ADB shell am force-stop ir.hellboykeys.keyboard
$ADB shell am start -n ir.hellboykeys.keyboard/.PlaygroundActivity --es lang fa --es theme dark
sleep 5
$ADB exec-out screencap -p > /workspace/work/hellboykeys-android/logs/t4_fa_dark.png
$ADB logcat -d | grep -E "HellboyTest|HellboyKeys|AndroidRuntime" | tail -30
