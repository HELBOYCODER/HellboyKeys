#!/bin/sh
# Final build smoke test + MainActivity screenshot
D=/workspace/work/hellboykeys-android/logs/final
$ADB install -r /workspace/projects/hellboykeys-android/build/HellboyKeys-debug.apk
$ADB logcat -c
$ADB shell am force-stop ir.hellboykeys.keyboard
$ADB shell am start -n ir.hellboykeys.keyboard/.MainActivity
sleep 4
$ADB exec-out screencap -p > $D/00_main.png
$ADB shell am force-stop ir.hellboykeys.keyboard
$ADB shell am start -n ir.hellboykeys.keyboard/.PlaygroundActivity --es lang en --es theme light
sleep 4
$ADB shell input tap 612 870
$ADB shell input tap 576 973
sleep 1
$ADB exec-out screencap -p > $D/15_smoke.png
$ADB logcat -d | grep -E "HellboyTest|HellboyKeys|AndroidRuntime" | tail -15
$ADB shell dumpsys package ir.hellboykeys.keyboard | grep -E "versionName|versionCode|debuggable" | head -5
