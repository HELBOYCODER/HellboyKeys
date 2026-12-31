#!/bin/sh
# Builds HellboyKeys-Android debug APK without Gradle (aapt2 + javac + d8 + zipalign + apksigner).
set -e
ROOT=$(cd "$(dirname "$0")" && pwd)
. /workspace/tools/android-env.sh

ANDROID_JAR="$ANDROID_HOME/platforms/android-35/android.jar"
BT="$ANDROID_HOME/build-tools/36.1.0"
OUT="$ROOT/build"
KS="/workspace/tools/android/debug.keystore"
[ -f "$KS" ] || KS="$HOME/.android/debug.keystore"

rm -rf "$OUT/classes" "$OUT/gen" "$OUT/dex"
mkdir -p "$OUT/classes" "$OUT/gen" "$OUT/dex"

echo "[1/5] aapt2 compile + link"
"$BT/aapt2" compile --dir "$ROOT/res" -o "$OUT/res.zip"
"$BT/aapt2" link -o "$OUT/base.apk" -I "$ANDROID_JAR" \
  --manifest "$ROOT/AndroidManifest.xml" -R "$OUT/res.zip" \
  --java "$OUT/gen" --min-sdk-version 24 --target-sdk-version 35 \
  --version-code 1 --version-name 1.0.0 --auto-add-overlay

echo "[2/5] javac"
find "$ROOT/java" "$OUT/gen" -name '*.java' > "$OUT/sources.txt"
javac -source 8 -target 8 -encoding UTF-8 -nowarn \
  -bootclasspath "$ANDROID_JAR" \
  -classpath "$ROOT/libs/vosk.jar:$ROOT/libs/jna.jar" \
  -d "$OUT/classes" @"$OUT/sources.txt"

echo "[3/5] d8"
find "$OUT/classes" -name '*.class' > "$OUT/classes.txt"
"$BT/d8" --release --min-api 24 --lib "$ANDROID_JAR" --output "$OUT/dex" \
  @"$OUT/classes.txt" "$ROOT/libs/vosk.jar" "$ROOT/libs/jna.jar"

echo "[4/5] pack + align"
python3 "$ROOT/tools/add_dex_libs.py" "$OUT/base.apk" "$OUT/dex/classes.dex" "$ROOT/libs/jni" "$ROOT/assets" "$OUT/unaligned.apk"
"$BT/zipalign" -f 4 "$OUT/unaligned.apk" "$OUT/aligned.apk"

echo "[5/5] sign"
"$BT/apksigner" sign --ks "$KS" --ks-pass pass:android --key-pass pass:android \
  --ks-key-alias androiddebugkey --out "$OUT/HellboyKeys-debug.apk" "$OUT/aligned.apk"
"$BT/apksigner" verify --print-certs "$OUT/HellboyKeys-debug.apk" | head -4
ls -la "$OUT/HellboyKeys-debug.apk"
