#!/bin/sh
set -x
$ADB install -r /workspace/projects/hellboykeys-android/build/HellboyKeys-debug.apk
$ADB shell ime list -s -a
$ADB shell ime enable ir.hellboykeys.keyboard/.HellboyImeService
$ADB shell ime set ir.hellboykeys.keyboard/.HellboyImeService
$ADB shell ime list -s
$ADB shell settings get secure default_input_method
$ADB shell am start -n ir.hellboykeys.keyboard/.MainActivity
sleep 5
$ADB exec-out screencap -p > /workspace/work/hellboykeys-android/logs/t1_main.png
$ADB logcat -d -s HellboyKeys HellboyTest AndroidRuntime | tail -40
ls -la /workspace/work/hellboykeys-android/logs/t1_main.png
