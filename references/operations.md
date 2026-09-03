# 操作说明

English: [English](operations.en.md)

## 运行时与认证

支持 Windows 10/11 x64 和 PowerShell 5.1+。`scripts/install-tools.ps1` 会在被 Git 忽略的 `tools/` 下安装 Portable Node.js 22.18.0、`@google/genai` 2.18.0 和 FFmpeg 9.0.1，并校验发布的归档文件/校验和。

API Key 的解析顺序：当前进程的 `GEMINI_API_KEY`，然后是 `config/config.local.json`。Key 只注入 Gemini 子进程；绝不打印、持久化或粘贴到对话中。

## 单次请求行为

`run.ps1` 使用 ffprobe 检查源视频、验证请求范围、准备一个可上传视频，然后发起一次 Interactions API 请求。它不会运行固定 Pass 1/Pass 2 提示词、隐藏分段或默认 `GAME_SPEC.md` 生成。

```powershell
& .\scripts\run.ps1 `
  -VideoPath 'D:\Videos\game.mp4' `
  -Question '01:20 到 02:45 的目标选择规则是什么？' `
  -Start '01:20' `
  -End '02:45' `
  -Audio Include `
  -Profile Balanced
```

- `-Question` 在语义上必需但不是 PowerShell Mandatory；空输入会返回 `clarification_required`，而不是交互提示。
- `-Start`、`-End` 支持秒数、`MM:SS`、`HH:MM:SS`；省略时分别表示零和源视频时长。
- 有效子范围使用 FFmpeg 输入 seek 和 `-t` 精确重编码；源文件不变。展示原视频时间前，需将 `manifest.timestampOffsetSeconds` 加到证据时间。
- 完全或部分范围错误返回 `invalid_time_range` 与 `clarificationPrompt`；调用方必须取得新的明确请求。
- `Audio Include` 是默认值；`Exclude` 使用 `-an`。源视频没有音轨时使用结果元数据/warnings，且不要声称有声音证据。
- `-OutputDirectory` 是可选项，会创建唯一子目录。

## 预设

| 预设 | 模型 | 思考 |
|---|---|---|
| Economy | `gemini-3.7-flash` | low |
| Balanced（默认） | `gemini-3.7-flash` | medium |
| Quality | `gemini-3.1-pro-preview` | high |

未知 Profile 会明确失败；额度错误绝不改变已选 Profile。输入限制错误时，要求用户选择更短范围，而不是启动隐藏分段。

## 进度与排障

stdout 始终只保留最终 JSON。执行期间 stderr 可输出 `[GVR_PROGRESS]` 加紧凑 JSON，其中包含 `stage`、`state`、`message`、`elapsedSeconds`；可转发或翻译这些事件，但不要混入 stdout。

FFprobe/FFmpeg 和 Gemini API 等待约每 15 秒发送心跳。工具安装只报告开始/结束，下载保留原有工具输出。事件只表示阶段和等待信号，绝不是百分比或预计剩余时间。

失败时保留 `stage`、`category`、`message`、重试字段和 `suggestedAction`。只有传入 `-OutputDirectory` 且运行目录存在时才保存 `ANALYSIS_ERROR.json`。临时上传文件会主动删除；清理 warning 不会丢弃已完成的 response。

`NOT_VERIFIED`：仍需要有效 Gemini API Key 才能验证付费真实视频上传、生成和远端清理的完整链路。
