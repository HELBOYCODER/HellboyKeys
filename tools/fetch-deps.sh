#!/bin/sh
# Downloads and unpacks the binary dependencies that are not stored in git:
#   - Vosk Android AAR 0.3.47 (Apache-2.0)  -> libs/vosk.jar + libs/jni/<abi>/libvosk.so
#   - JNA 5.13.0 AAR (LGPL-2.1+/Apache-2.0) -> libs/jna.jar + libs/jni/<abi>/libjnidispatch.so
#   - Vosk small models (Apache-2.0)        -> assets/models/fa, assets/models/en
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
CACHE="$ROOT/.deps"
mkdir -p "$CACHE" "$ROOT/libs/jni/x86_64" "$ROOT/libs/jni/arm64-v8a" "$ROOT/libs/jni/armeabi-v7a" "$ROOT/assets/models"

fetch() {
  url="$1"; out="$2"; want="$3"
  if [ ! -f "$out" ] || ! echo "$want  $out" | sha256sum -c - >/dev/null 2>&1; then
    echo "downloading $url"
    curl -fL --retry 3 -o "$out" "$url"
  fi
  echo "$want  $out" | sha256sum -c -
}

fetch "https://repo1.maven.org/maven2/com/alphacephei/vosk-android/0.3.47/vosk-android-0.3.47.aar" "$CACHE/vosk-aar.zip" "e3b82bb877753569f5e5f007807e4bc6165c34ba04e772d1df93552af0d27ffa"
fetch "https://repo1.maven.org/maven2/net/java/dev/jna/jna/5.13.0/jna-5.13.0.aar" "$CACHE/jna.zip" "3a03daf5a7212201c3a9b44f734dfc9babb3addcb5cbfa639f9f535e887925c0"
fetch "https://alphacephei.com/vosk/models/vosk-model-small-fa-0.42.zip" "$CACHE/fa.zip" "977cb5faa538f3a835ccfd35f5f6d8284b5c450b89c700b9bd4736b66536ad46"
fetch "https://alphacephei.com/vosk/models/vosk-model-small-en-us-0.15.zip" "$CACHE/en.zip" "30f26242c4eb449f948e42cb302dd7a686cb29a3423a8367f99ff41780942498"

python3 - "$ROOT" "$CACHE" <<'PY'
import os, sys, zipfile
root, cache = sys.argv[1], sys.argv[2]
abis = ["x86_64", "arm64-v8a", "armeabi-v7a"]
with zipfile.ZipFile(os.path.join(cache, "vosk-aar.zip")) as z:
    open(os.path.join(root, "libs", "vosk.jar"), "wb").write(z.read("classes.jar"))
    for abi in abis:
        open(os.path.join(root, "libs", "jni", abi, "libvosk.so"), "wb").write(z.read("jni/%s/libvosk.so" % abi))
with zipfile.ZipFile(os.path.join(cache, "jna.zip")) as z:
    open(os.path.join(root, "libs", "jna.jar"), "wb").write(z.read("classes.jar"))
    for abi in abis:
        open(os.path.join(root, "libs", "jni", abi, "libjnidispatch.so"), "wb").write(z.read("jni/%s/libjnidispatch.so" % abi))
for zp, name, out in [("fa.zip", "vosk-model-small-fa-0.42", "fa"),
                      ("en.zip", "vosk-model-small-en-us-0.15", "en")]:
    with zipfile.ZipFile(os.path.join(cache, zp)) as z:
        for m in z.namelist():
            if not m.startswith(name + "/") or "/test/" in m or m.endswith("/"):
                continue
            rel = m[len(name) + 1:]
            dst = os.path.join(root, "assets", "models", out, rel)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            open(dst, "wb").write(z.read(m))
print("deps ready: libs/ + assets/models/fa + assets/models/en")
PY
