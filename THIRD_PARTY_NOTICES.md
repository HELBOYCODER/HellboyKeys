# Third-party notices — HellboyKeys for Android

HellboyKeys-Android is released under **GPL-3.0-or-later** (see `LICENSE`). It bundles or
links the following third-party components; their licenses remain their own:

| Component | Use | License | Source |
|---|---|---|---|
| Vosk API / `vosk-android` 0.3.47 (`org.vosk.*`, `libvosk.so`) | Offline speech recognition | Apache-2.0 | https://github.com/alphacep/vosk-api |
| Vosk small models `vosk-model-small-fa-0.42`, `vosk-model-small-en-us-0.15` | Speech models (Persian / English) | Apache-2.0 (© Alpha Cephei Inc.) | https://alphacephei.com/vosk/models |
| JNA 5.13.0 (`com.sun.jna.*`, `libjnidispatch.so`) | Java bindings used by Vosk | LGPL-2.1-or-later or Apache-2.0 (dual) | https://github.com/java-native-access/jna |
| Inter (Regular / Medium / SemiBold) | Latin keyboard and suggestion font | SIL Open Font License 1.1 | https://github.com/rsms/inter |
| Vazirmatn (Regular / Medium / SemiBold) | Persian keyboard and suggestion font | SIL Open Font License 1.1 | https://github.com/rastikerdar/vazirmatn |
| FrequencyWords word lists (`en_50k.txt`, `fa_50k.txt`, trimmed to 20k) | Suggestion engine dictionary | MIT (© Hermit Dave; word counts derived from OpenSubtitles) | https://github.com/hermitdave/FrequencyWords |
| Test voice samples (`assets/samples/*.wav`) | Offline voice self-test | Generated with Microsoft Edge TTS (edge-tts) for this project | — |

Notes:
- HellboyKeys has **no INTERNET permission**; the Vosk models are bundled in the APK and
  recognition runs fully offline on the device.
- `tools/fetch-deps.sh` downloads the Vosk/JNA AARs and models at build time from their
  official sources (with SHA-256 checks); those binaries are not stored in this repository.
