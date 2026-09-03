---
name: video-analysis
description: 使用 Gemini API 按用户当前问题分析本地视频，支持可选时间范围和音频控制。用于分析或逆向本地视频时。
---

# 视频分析

English: [English reference](SKILL.en.md)

Gemini 只分析用户指定的本地视频证据。Codex 负责对话：目标不明时提问，并决定后续是否整理文档或实施开发。

## 调用

1. 提取本地视频路径、实际问题、可选时间范围、音频偏好和 Profile。复用对话中已经明确的目标；若目标仍不清楚，只问一个问题，询问用户想了解什么，并仅将“整体概览”作为明确选项。此时不要调用 Gemini。
2. 不区分大小写地解析 Economy、Balanced、Quality；默认 Balanced。普通用户无需修改配置文件。
3. 仅当问题依赖声音、对白、音乐或音效时才先检查源视频：

```powershell
& "<skill-root>\scripts\inspect-video.ps1" -VideoPath '<absolute-video-path>'
```

   若 `hasAudio` 为 false，说明无法提供声音证据，并等待用户回答是否继续仅画面分析；得到答复前不发起付费 Gemini 请求。

4. 每个明确目标都执行一次分析请求：

```powershell
& "<skill-root>\scripts\run.ps1" -VideoPath '<absolute-video-path>' -Question '<当前用户问题>' -Profile Balanced
```

   仅在用户指定片段时传入 `-Start`、`-End`。时间支持秒数、`MM:SS`、`HH:MM:SS`；有效范围会在上传前本地裁剪。仅在用户要求排除声音时传入 `-Audio Exclude`，否则使用 `Include`。只有用户明确要求保存时才传入 `-OutputDirectory`。

5. 成功时使用唯一的 `response` 字段回答。将每个片段相对的证据时间加上 `manifest.timestampOffsetSeconds` 后，以原视频时间展示；不要改写无关持续时间、计数或非证据时间。依据 `manifest.sourceHasAudio`、`manifest.analyzedHasAudio` 和 `manifest.warnings` 限定声音相关结论。
6. 失败时显示 `stage`、`category`、`message` 和 `suggestedAction`。遇到 `clarification_required` 或 `invalid_time_range`，使用 `clarificationPrompt` 并等待新的请求。仅在技术重试耗尽后才询问返回的 `confirmationPrompt`。
7. 运行中，将 stderr 内以 `[GVR_PROGRESS]` 开头的行视为紧凑 JSON 事件。可按需翻译真实阶段变化；它们只是文字状态，不是百分比、预计剩余时间或原生进度条。没有新事件时不要猜测进度。

## 安全与输出

- 先验证时长，再检查 API Key 或上传。完全或部分越界都必须要求新的明确范围，绝不静默截断。
- 源视频绝不修改、移动或删除。`Audio Exclude` 会移除上传候选媒体的音轨；`Include` 保留可用音频。
- 默认不写入项目文档。`-OutputDirectory` 会创建唯一运行目录，其中包含 `ANALYSIS.md`、`VIDEO_METADATA.json`、`ANALYSIS_MANIFEST.json`。
- `GAME_SPEC.md` 是可选产物，只有用户明确要求 Codex 整理已确认结论时才创建。
- API Key 只能来自 `GEMINI_API_KEY` 或 `config/config.local.json`；绝不要求用户把 Key 粘贴到对话中。

## 预设

| 预设 | 模型 | 思考 |
|---|---|---|
| Economy | `gemini-3.7-flash` | low |
| Balanced（默认） | `gemini-3.7-flash` | medium |
| Quality | `gemini-3.1-pro-preview` | high |

未知 Profile 必须明确失败；额度错误绝不自动降低 Profile。

仅在安装、排障或需要高级命令细节时阅读 [操作说明](references/operations.md)。
