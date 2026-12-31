#!/bin/sh
# Prefilled text screenshots (dark EN, light FA, dark FA)
D=/workspace/work/hellboykeys-android/logs/final
$ADB shell "am force-stop ir.hellboykeys.keyboard"
$ADB shell "am start -n ir.hellboykeys.keyboard/.PlaygroundActivity --es lang en --es theme dark --es text 'Hello world'" >/dev/null
sleep 3
$ADB exec-out screencap -p > $D/03_en_dark.png
$ADB shell "am force-stop ir.hellboykeys.keyboard"
$ADB shell "am start -n ir.hellboykeys.keyboard/.PlaygroundActivity --es lang fa --es theme light --es text 'سلام دنیا'" >/dev/null
sleep 3
$ADB exec-out screencap -p > $D/04_fa_light.png
$ADB shell "am force-stop ir.hellboykeys.keyboard"
$ADB shell "am start -n ir.hellboykeys.keyboard/.PlaygroundActivity --es lang fa --es theme dark --es text 'می‌خواهم بنویسم'" >/dev/null
sleep 3
$ADB exec-out screencap -p > $D/05_fa_dark.png
ls -la $D/03_en_dark.png $D/04_fa_light.png $D/05_fa_dark.png
