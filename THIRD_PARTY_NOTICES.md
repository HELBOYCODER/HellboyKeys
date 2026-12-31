# Third-party notices

HellboyKeys Phase 1 is MIT licensed (see [`LICENSE`](LICENSE)). No code or model
file from the reference repositories below is bundled in Phase 1.

## Design inspiration and adapted IPC pattern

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
- `aminghaseminia/telegram-offline-asr-tinyasr` — GPL-3.0-or-later — Rust
  `tinyasr` engine and TZF7 model packs, planned for Phase 2. Linking it makes
  the combined distributed work GPL-3.0-or-later.
