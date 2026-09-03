# Operations

中文：[中文](operations.md)

## Runtime and authentication

Windows 10/11 x64 and PowerShell 5.1+ are supported. `scripts/install-tools.ps1` installs portable Node.js 22.18.0, `@google/genai` 2.18.0, and FFmpeg 9.0.1 under Git-ignored `tools/`. The installer verifies published archives and checksums.

API-key resolution order is process-local `GEMINI_API_KEY`, then `config/config.local.json`. The key is injected only into Gemini child processes; never print, persist, or paste it into chat.

## One-request behavior

`run.ps1` checks the source with ffprobe, validates the requested range, prepares one uploadable video, and makes one Interactions API request. It does not run fixed Pass 1/Pass 2 prompts, hidden segmentation, or default `GAME_SPEC.md` generation.

```powershell
& .\scripts\run.ps1 `
  -VideoPath 'D:\Videos\game.mp4' `
  -Question 'How are targets selected from 01:20 to 02:45?' `
  -Start '01:20' `
  -End '02:45' `
  -Audio Include `
  -Profile Balanced
```

- `-Question` is semantically required but not PowerShell-mandatory, so empty input returns `clarification_required` rather than an interactive prompt.
- `-Start` and `-End` accept seconds, `MM:SS`, or `HH:MM:SS`; omitted values mean zero and source duration.
- Valid sub-ranges are accurately re-encoded using FFmpeg input seek and `-t`; source files are unchanged. Add `manifest.timestampOffsetSeconds` to evidence timestamps before presenting original-video time.
- Full or partial range errors return `invalid_time_range` and `clarificationPrompt`; callers must obtain a new explicit request.
- `Audio Include` is default; `Exclude` applies `-an`. If no source audio exists, use result metadata/warnings and do not claim audio evidence.
- `-OutputDirectory` is opt-in and creates a unique child directory.

## Profiles

| Profile | Model | Thinking |
|---|---|---|
| Economy | `gemini-3.7-flash` | low |
| Balanced (default) | `gemini-3.7-flash` | medium |
| Quality | `gemini-3.1-pro-preview` | high |

Unknown Profiles fail explicitly. Quota failure never changes the selected Profile. For input-limit errors, ask the user to select a shorter range rather than starting hidden segmentation.

## Progress and troubleshooting

stdout remains final JSON only. During execution, stderr may emit `[GVR_PROGRESS]` followed by compact JSON with `stage`, `state`, `message`, and `elapsedSeconds`; forward or translate these events without mixing them into stdout.

FFprobe/FFmpeg and Gemini API waits emit heartbeats about every 15 seconds. Tool installation reports start/end only while downloads retain existing tool output. Events are stages and waiting signals, never percentages or ETAs.

On failure, preserve `stage`, `category`, `message`, retry fields, and `suggestedAction`. `ANALYSIS_ERROR.json` is saved only when `-OutputDirectory` was supplied and the run directory exists. Temporary uploaded files are proactively deleted; cleanup warnings do not discard an already completed response.

`NOT_VERIFIED`: a valid Gemini API key is still required to prove a paid real-video upload, generation, and remote-cleanup round trip.
