# 第三方运行时说明

English: [English](THIRD_PARTY_NOTICES.en.md)

第三方运行时二进制文件下载到被 Git 忽略的本地 `tools/` 目录，不作为本 MIT 许可证仓库的一部分进行分发。

| 组件 | 固定版本 | 来源 | 校验 | 许可证 |
| --- | --- | --- | --- | --- |
| Node.js Windows x64 压缩包 | 22.18.0 | `https://nodejs.org/dist/v22.18.0/node-v22.18.0-win-x64.zip` | 匹配官方 `SHASUMS256.txt` 条目 | Node.js 项目许可证 |
| Google GenAI SDK npm 包 | 2.18.0 | 来自 npm 的 `@google/genai@2.18.0` | npm 包完整性和生成的 lockfile | Apache-2.0 |
| FFmpeg Windows x64 essentials | 9.0.1 | `https://www.gyan.dev/ffmpeg/builds/packages/ffmpeg-9.0.1-essentials_build.zip` | SHA-256 `fec81ae03971d9dd4be3ebe02e263bd2ec1d789483f931bdba5f5715e65da2e9` | GPLv3 构建 |

FFmpeg 发布源代码而非官方 Windows 二进制文件，并在 `https://ffmpeg.org/download.html` 将 gyan.dev 列为 Windows 构建提供方。所选构建包含通过 `libx264` 实现的静态 H.264 编码。

许可证参考：

- Node.js: https://github.com/nodejs/node/blob/main/LICENSE
- Google GenAI SDK: https://github.com/googleapis/js-genai/blob/main/LICENSE
- FFmpeg 法律信息: https://ffmpeg.org/legal.html
- gyan.dev 构建信息: https://www.gyan.dev/ffmpeg/builds/
