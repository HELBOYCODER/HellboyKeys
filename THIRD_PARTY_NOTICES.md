# Third-party notices

HellboyKeys Phase 2 links and distributes **GPL-3.0-or-later** components
(`tinyasr` engine source and TZF7 model weights). The combined work — the host
app, keyboard extension, Live Activity extension, vendored engine and bundled
models — is therefore distributed under the **GNU General Public License v3.0
or later**. The full license text is in [`LICENSE`](LICENSE); the engine's own
copy is in [`vendor/tinyasr/LICENSE`](vendor/tinyasr/LICENSE). Source for
everything distributed is this repository (public).

## tinyasr — speech recognition engine (GPL-3.0-or-later)

- Vendored source: [`vendor/tinyasr/`](vendor/tinyasr) (`src/`, `include/tinyasr.h`,
  `Cargo.toml`, `Cargo.lock`), built for `aarch64-apple-ios` in CI and linked
  statically into `HellboyKeysApp` as `libtinyasr.a`.
- Taken from: <https://github.com/aminghaseminia/telegram-offline-asr-tinyasr>
  commit `3b29a488598a7bd3d50cbff3db38002f7c3d9693` (2026-12-08), which vendors
  the upstream engine <https://github.com/dkaraush/tinyasr> at commit
  `5144cc9dc6251fc6f451d59f3431e1664ab07fc3`.
- License: **GPL-3.0-or-later** (declared in `vendor/tinyasr/Cargo.toml` and
  `vendor/tinyasr/LICENSE`).
- Modifications: none to the Rust engine source. Build only: target
  `aarch64-apple-ios`, `--features c-api` (the `c-api` feature ships in the
  upstream repository). Swift wrapper `HellboyKeysApp/TinyASREngine.swift` and
  `HellboyKeysApp/HellboyKeysApp-Bridging-Header.h` are HellboyKeys code under
  the same GPL-3.0-or-later.

## TZF7 `en-fa` model and Silero VAD (bundled resources)

Fetched from the `v0.1.0` release of `aminghaseminia/telegram-offline-asr-tinyasr`
and verified by SHA-256 in `.github/workflows/build-unsigned-ipa.yml`:

| File in app bundle | Size | SHA-256 (unpacked) | Origin | License |
| --- | --- | --- | --- | --- |
| `en-fa.tzf` | 34,619,127 bytes | `35464d05b0f542c898a1194fb7d5abcb99f2743760abcf4dc48934e08a0583c8` | `dkaraush/tinyasr` models @ `5144cc9` via the release mirror (`en-fa.tzf.gz` sha256 `026ec5da…b2e20`) | GPL-3.0-or-later |
| `silero_vad.onnx` | 2,204,103 bytes | `f6f4407b41e05e277e7f5cfd9b9ae957b1dfe763c6076a934734c0b448e09b31` | Silero VAD v5/6 ONNX via the same release mirror (`silero_vad.onnx.gz` sha256 `4f4fd094…fbc13`) | MIT (Silero VAD, `snakers4/silero-vad`) |

Silero VAD MIT notice: Copyright (c) Silero Team. Permission is hereby granted,
free of charge, to any person obtaining a copy of this software and associated
documentation files (the "Software"), to deal in the Software without
restriction, including without limitation the rights to use, copy, modify,
merge, publish, distribute, sublicense, and/or sell copies of the Software, and
to permit persons to whom the Software is furnished to do so, subject to the
following conditions: the above copyright notice and this permission notice
shall be included in all copies or substantial portions of the Software. THE
SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED,
INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A
PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

## Design inspiration and adapted IPC pattern (MIT, GPL-compatible)

The keyboard ↔ host handoff pattern (payloadless Darwin notifications plus a
loopback-only result server and client) was adapted from **VoiceKeys**:

- Repository: https://github.com/davidcjw/voicekeys
- Copyright (c) 2026 David
- License: MIT

```text
MIT License

Copyright (c) 2026 David

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Reference repositories inspected (not bundled)

- `davidcjw/voicekeys` — MIT — iOS keyboard voice-flow reference.
- `getdictus/dictus-ios` — MIT — iOS offline dictation keyboard UI reference.
- `ampl0/persian-offline-stt` — MIT repository code plus a proprietary Telegram
  binary/model notice (`NOTICE.md`); Android-only, not reused here.
- `aminghaseminia/telegram-offline-asr-tinyasr` — GPL-3.0-or-later — **bundled
  in Phase 2** (engine source, `en-fa` model, Silero VAD as listed above).

## Design skills consulted (read-only, no code bundled)

`dev-library/repos/emilkowalski-skills` (MIT), `impeccable` (Apache-2.0),
`taste-skill` (MIT), `dimensional-drawing` (MIT), `hallmark` (MIT),
`replica-design` (MIT), `persian-writing` (MIT), `qa-skills` (MIT),
`vibe-security-skill` (MIT). No code, assets or fonts from these repositories
are included in HellboyKeys; they informed interaction and visual decisions only.
