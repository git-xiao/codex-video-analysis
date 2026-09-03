# 变更记录

English: [English](CHANGELOG.en.md)

## 2.2.1 - 2026-09-03

### 新增

- 通过 stderr 新增紧凑 `[GVR_PROGRESS]` JSON 阶段事件，不混入最终 stdout JSON。
- 视频检查、范围校验、预处理、Gemini 模型验证、上传、文件处理、生成、保存和清理报告真实开始/完成状态。
- FFprobe/FFmpeg 与 Gemini API 等待约每 15 秒发送真实 elapsedSeconds 心跳；首次工具安装仅报告开始/结束，下载继续使用原工具输出。

- 新增单次、按当前对话问题的视频分析接口。
- 新增 `-Start`、`-End` 时间范围与 `-Audio Include|Exclude` 控制。
- 新增可选 `-OutputDirectory`，保存 `ANALYSIS.md`、`VIDEO_METADATA.json`、`ANALYSIS_MANIFEST.json`。
- 新增源视频时间偏移、实际范围、音频状态和所选 Profile 元数据。

### 变更

- 移除默认固定双 Pass、分段回退、全局综合和 `GAME_SPEC.md` 输出流程。
- 将 Economy、Balanced、Quality 改为单次调用质量预设；Balanced 为默认。
- 有效子范围会在上传前本地精确裁剪；范围错误会明确拒绝，绝不静默截断。
- 默认保留源视频音频；Exclude 会移除上传候选媒体的音轨。
- 用 `-Question` 与可选 `-OutputDirectory` 替代 `-ProjectRoot`、`-AdditionalRequirements`。

### 迁移

- 将旧调用替换为 `run.ps1 -VideoPath <path> -Question <question>`。
- 仅在需要保存产物时传入 `-OutputDirectory`；运行不再默认写入项目 `docs/`。
- 旧 `gemini-pass1.ps1`、`gemini-pass2.ps1`、`split-video.ps1`、`validate-output.ps1` 不再是工作流入口。
