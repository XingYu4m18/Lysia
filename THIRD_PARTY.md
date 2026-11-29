# Third-party components and protocol licenses

Flutter and Dart dependencies are pinned by `pubspec.lock`. Their full notices are bundled in the Flutter build's `NOTICES.Z` asset. Windows runtime environments use the machine's Microsoft Edge WebView2 Runtime and Windows Media Foundation; Android uses Android `MediaProjection` (`AudioPlaybackCapture`), `MediaCodec`/`MediaExtractor`, and Android System WebView.

The Windows and Android runner scaffolding and Flutter-generated template code retain Flutter's BSD 3-Clause terms; see `licenses/Flutter-LICENSE`. This repository's `PolyForm Noncommercial License 1.0.0` (`LICENSE`) applies only to original project code and does not replace, restrict, or expand third-party rights or upstream licenses.

## License compatibility summary

| Component / Reference | Upstream Project | License | How Lysia uses it |
| --- | --- | --- | --- |
| Original application code | `XingYu4m18/Lysia` | PolyForm Noncommercial 1.0.0 | Repository code (`LICENSE`), noncommercial / source-available |
| Shazam signature & peak picking (`lib/shazam.dart`) | `shazamio/shazamio-core` v2.1.0, `shazamio/ShazamIO` | MIT License | Clean-room Dart implementation from MIT protocol spec |
| KuGou recognition protocol (`lib/recognition.dart`) | `zhzipu/LX-N-X-Music` | Apache License 2.0 | Protocol & header format reference; client-facing endpoint |
| NetEase request structure (`lib/recognition.dart`) | `NeteaseCloudMusicApiEnhanced/api-enhanced` | MIT License | HTTP request wrapper format reference |
| NetEase AFP JS/WASM (`assets/afp/afp*.js`) | `mos9527/ncm-afp` (unavailable upstream) | Unverified | **Excluded** from git and `-PublicRelease` binaries |
| LX Music URL Scheme (`lib/lx_music.dart`) | `lyswhut/lx-music-desktop`, `lyswhut/lx-music-mobile` | Apache License 2.0 | External `lxmusic://` URI invocation only; zero LX source bundled |
| OGG Vorbis decoder (`windows/runner/vendor/stb_vorbis.c`) | `nothings/stb` | Public Domain / MIT License | Bundled C decoder compiled on Windows |
| Flutter & key Pub packages (`flutter_acrylic`, `flutter_inappwebview`, `sqlite3`, `crypto`) | Respective Pub / Flutter authors | BSD-3-Clause / MIT / Apache-2.0 | Pinned in `pubspec.lock`, notices packaged in `NOTICES.Z` |

## Shazam signature generation (`lib/shazam.dart`)

`lib/shazam.dart` is a clean-room Dart implementation of the Shazam acoustic signature wire format (`data:audio/vnd.shazam.sig;base64,...`) and spectral peak-picking algorithm, authored from the specification and constants documented by:

- `shazamio/shazamio-core` v2.1.0: https://github.com/shazamio/shazamio-core (MIT License; upstream clean-room rewrite introduced in 2.x to eliminate legacy GPL-3.0 `SongRec` code)
- `shazamio/ShazamIO`: https://github.com/shazamio/ShazamIO (MIT License)

**Strict GPL exclusion boundary:** `Lysia` does **not** use, copy, link, or derive from `marin-m/SongRec`, `BayernMuller/vibra` (both GPL-3.0), or `shazam_identifier`. Recognition queries call Shazam's client-facing `amp.shazam.com` discovery endpoint; availability of an unofficial endpoint is not a guarantee of service or platform authorization.

### shazamio-core MIT notice

```text
MIT License

Copyright (c) 2024 dotX12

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

### ShazamIO MIT notice

```text
MIT License

Copyright (c) 2021 dotX12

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

## NetEase AFP runtime

Locally tested `assets/afp/afp.js` and `assets/afp/afp.wasm.js` were obtained from:
https://github.com/NeteaseCloudMusicApiEnhanced/api-enhanced/tree/main/public/audio_match_demo

That demo credits https://github.com/mos9527/ncm-afp and a browser extension implementation. Because the credited upstream repository (`mos9527/ncm-afp`) is unavailable and the compiled runtime assets' independent redistribution rights have not been established, these two files are excluded from this public source repository and `-PublicRelease` binaries. The enclosing API repository's root MIT license (`Copyright (c) 2013-2022 Binaryify`) alone is not treated here as proof of redistribution rights for the compiled AFP files. See `assets/afp/README.md` for provenance and checksums.

## Recognition protocol and player integration references

- **NetEase HTTP request structure** (`module/audio_match.js`):
  https://github.com/NeteaseCloudMusicApiEnhanced/api-enhanced — **MIT License** (`Copyright (c) 2013-2022 Binaryify`)
- **KuGou recognition protocol & client headers** (`src/core/musicRecognition/engines/kugou.ts`):
  https://github.com/zhzipu/LX-N-X-Music — **Apache License 2.0**
- **LX Music URL Scheme** (`lxmusic://music/searchPlay`, `lxmusic://music/search`):
  https://github.com/lyswhut/lx-music-desktop and https://github.com/lyswhut/lx-music-mobile — **Apache License 2.0**

Lysia implements the NetEase and KuGou HTTP payloads and LX Music `lxmusic://` URI encoding cleanly in Dart and launches external OS URL handlers only. Availability of client-facing endpoints is not a guarantee of service or a grant of platform authorization.

## Test fixtures

End-to-end verification of `lib/shazam.dart` uses an externally fetched copy of the public fixture from ShazamIO:
https://github.com/shazamio/ShazamIO/blob/master/examples/data/Gloria.ogg

No music test fixtures are committed to the repository or bundled in release packages.

## OGG Vorbis decoding

`windows/runner/vendor/stb_vorbis.c` comes from https://github.com/nothings/stb/blob/master/stb_vorbis.c. The upstream file carries public-domain / MIT alternative licensing text and is compiled into Windows builds for OGG Vorbis decoding while retaining its full upstream notice. Other supported formats use Windows Media Foundation on Windows and `MediaCodec`/`MediaExtractor` on Android.

### stb_vorbis MIT notice

ALTERNATIVE A - MIT License
Copyright (c) 2017 Sean Barrett
Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies
of the Software, and to permit persons to whom the Software is furnished to do
so, subject to the following conditions:
The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.
THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
