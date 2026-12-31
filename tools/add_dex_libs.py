#!/usr/bin/env python3
"""Packs classes.dex, native libs and assets into an aapt2-linked APK (no Gradle needed)."""
import os
import sys
import zipfile

def main():
    base_apk, dex_path, jni_dir, assets_dir, out_apk = sys.argv[1:6]
    with zipfile.ZipFile(base_apk, "r") as zin, zipfile.ZipFile(out_apk, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as zout:
        for item in zin.infolist():
            data = zin.read(item.filename)
            zi = zipfile.ZipInfo(item.filename, date_time=item.date_time)
            zi.external_attr = item.external_attr
            zi.compress_type = item.compress_type
            zout.writestr(zi, data)
        # classes.dex (deflated)
        with open(dex_path, "rb") as f:
            zout.writestr("classes.dex", f.read())
        # native libs (deflated; manifest sets extractNativeLibs=true)
        for abi in sorted(os.listdir(jni_dir)):
            d = os.path.join(jni_dir, abi)
            if not os.path.isdir(d):
                continue
            for fn in sorted(os.listdir(d)):
                if fn.endswith(".so"):
                    with open(os.path.join(d, fn), "rb") as f:
                        zout.writestr("lib/%s/%s" % (abi, fn), f.read(), compresslevel=9)
        # assets
        for dirpath, _, files in os.walk(assets_dir):
            for fn in sorted(files):
                full = os.path.join(dirpath, fn)
                rel = os.path.relpath(full, assets_dir).replace(os.sep, "/")
                with open(full, "rb") as f:
                    zout.writestr("assets/" + rel, f.read(), compresslevel=9)
    print("packed", out_apk, "%.1f MB" % (os.path.getsize(out_apk) / 1e6))

if __name__ == "__main__":
    main()
