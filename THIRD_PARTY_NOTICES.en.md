# Third-party runtime notices

中文：[中文](THIRD_PARTY_NOTICES.md)

Third-party runtime binaries are downloaded locally into Git-ignored `tools/` directories and are not distributed as part of this MIT-licensed repository.

| Component | Pinned version | Source | Verification | License |
| --- | --- | --- | --- | --- |
| Node.js Windows x64 ZIP | 22.18.0 | `https://nodejs.org/dist/v22.18.0/node-v22.18.0-win-x64.zip` | Matching official `SHASUMS256.txt` entry | Node.js project license |
| Google GenAI SDK npm package | 2.18.0 | `@google/genai@2.18.0` from npm | npm package integrity and generated lockfile | Apache-2.0 |
| FFmpeg Windows x64 essentials | 9.0.1 | `https://www.gyan.dev/ffmpeg/builds/packages/ffmpeg-9.0.1-essentials_build.zip` | SHA-256 `fec81ae03971d9dd4be3ebe02e263bd2ec1d789483f931bdba5f5715e65da2e9` | GPLv3 build |

FFmpeg publishes source rather than official Windows binaries and lists gyan.dev as a Windows build provider at `https://ffmpeg.org/download.html`. The selected build includes static H.264 encoding through `libx264`.

License references:

- Node.js: https://github.com/nodejs/node/blob/main/LICENSE
- Google GenAI SDK: https://github.com/googleapis/js-genai/blob/main/LICENSE
- FFmpeg legal information: https://ffmpeg.org/legal.html
- gyan.dev build information: https://www.gyan.dev/ffmpeg/builds/
