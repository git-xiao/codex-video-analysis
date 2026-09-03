# 视频分析

English: [English](README.en.md)

面向 Windows 的 Codex Skill：通过 Gemini API 回答当前对话中关于本地视频的问题。它默认不进行游戏复刻、不生成规格文档，也不修改项目。

## 使用

```text
分析 D:\Videos\game.mp4 的 01:20 到 02:45：目标如何选择？
分析 D:\Videos\game.mp4，包含声音：攻击音效和命中有什么关系？
使用高质量模式分析 D:\Videos\game.mp4 的整体流程。
```

若用户只说“分析视频”而没有目标，Skill 会先问一个关键问题。只有用户明确要求时才进行整体概览。

```powershell
& .\scripts\run.ps1 -VideoPath 'D:\Videos\game.mp4' -Question '目标如何选择？' -Start '01:20' -End '02:45' -Audio Include -Profile Balanced
```

时间支持秒数（可含小数）、`MM:SS`、`HH:MM:SS`。有效子范围会在上传前本地精确裁剪。Gemini 的证据时间相对于片段；展示原视频时间时需加上 `manifest.timestampOffsetSeconds`。完全越界、部分越界和无效范围都会返回结构化澄清，不会静默截断或调用 Gemini。

## 音频

`-Audio Include` 是默认值，会保留可用源音频。`-Audio Exclude` 会移除上传候选媒体的音轨。若源视频没有音频，`manifest.sourceHasAudio=false` 和 warnings 会明确说明；不要声称已分析声音、对白、音乐或音效。

若问题依赖声音，先检查视频；没有音轨时先询问用户是否需要仅画面分析。

## 预设

| 预设 | 模型 | 思考 | 典型用途 |
|---|---|---|---|
| Economy | `gemini-3.7-flash` | low | 初筛 |
| Balanced（默认） | `gemini-3.7-flash` | medium | 大多数问题 |
| Quality | `gemini-3.1-pro-preview` | high | 复杂机制或准备复刻 |

Profile 名称不区分大小写。未知名称会明确失败，额度错误绝不自动降低已选 Profile。

## 输出与进度

stdout 只包含最终成功或失败 JSON，现有 `ConvertFrom-Json` 调用不受影响。成功结果只有一个 `response` 字段和 `manifest`。只有传入 `-OutputDirectory` 才会保存唯一运行目录，其中包含 `ANALYSIS.md`、`VIDEO_METADATA.json`、`ANALYSIS_MANIFEST.json`。

stderr 可输出带有真实阶段和耗时的 `[GVR_PROGRESS]{...}` 事件。FFprobe/FFmpeg 和 Gemini API 等待约每 15 秒发送心跳；首次工具安装只报告开始/结束，下载继续使用原工具输出。事件不是百分比、预计剩余时间或原生进度条。

`GAME_SPEC.md` 不是默认产物。只有用户明确要求 Codex 整理已确认结论时才创建。

## API Key、运行时与迁移

Key 来自当前进程的 `GEMINI_API_KEY` 或 `config/config.local.json`；绝不粘贴到对话或提交到 Git。首次运行会在 `tools/` 下安装固定版本的 Node.js、官方 Google GenAI SDK 和 FFmpeg；不依赖 Gemini CLI 或系统 PATH。

仓库仍位于 `E:\codex-skills\game-video-reverse`；安装的 Skill 目录为 `C:\Users\SweetGame\.agents\skills\video-analysis`。重命名旧 `$game-video-reverse` 安装路径而不是保留两个名称；当前调用使用 `$video-analysis`。

## 许可证与来源

仓库代码使用 MIT License。Google GenAI SDK 使用 Apache-2.0；Node.js 使用其项目许可证；gyan.dev essentials FFmpeg 构建为 GPLv3。固定版本、来源和校验值见 [第三方说明](THIRD_PARTY_NOTICES.md)。

参考：[Gemini 3.7 Flash](https://ai.google.dev/gemini-api/docs/models/gemini-3.7-flash)、[视频理解与 Files API](https://ai.google.dev/gemini-api/docs/video-understanding)、[Gemini Thinking](https://ai.google.dev/gemini-api/docs/thinking)、[FFmpeg Windows builds](https://ffmpeg.org/download.html)。

版本记录：[CHANGELOG.md](CHANGELOG.md)。当前版本：[VERSION](VERSION)。
