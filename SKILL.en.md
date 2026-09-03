# Video Analysis

中文：[中文正式入口](SKILL.md)

This is an English reference. `SKILL.md` is the only formal Skill entrypoint and is not meant to be read together with this file at runtime.

Gemini analyzes only the requested local-video evidence. Codex owns the conversation: it asks for a missing goal and decides whether later documentation or implementation work is warranted.

## Invocation

1. Extract the local video path, actual question, optional time range, audio preference, and Profile. Reuse a clear goal already present in the conversation. If no goal is clear, ask exactly one question about what the user wants to learn; offer an overall overview only as an explicit option. Do not call Gemini first.
2. Resolve Economy, Balanced, or Quality case-insensitively. Default to Balanced. Do not require ordinary users to edit configuration.
3. Only when the question requires sound, dialogue, music, or effects, inspect the source first:

```powershell
& "<skill-root>\scripts\inspect-video.ps1" -VideoPath '<absolute-video-path>'
```

   If `hasAudio` is false, explain that sound evidence is unavailable and wait for the user's answer about visual-only analysis before making a paid Gemini request.

4. Run one analysis request for every clear goal:

```powershell
& "<skill-root>\scripts\run.ps1" -VideoPath '<absolute-video-path>' -Question '<current-user-question>' -Profile Balanced
```

   Add `-Start` and `-End` only for a user-specified range. Times accept seconds, `MM:SS`, or `HH:MM:SS`; valid ranges are locally clipped before upload. Add `-Audio Exclude` only when the user asks to exclude audio; otherwise use `Include`. Use `-OutputDirectory` only when the user explicitly asks to save artifacts.

5. On success, answer using the single `response` field. Add `manifest.timestampOffsetSeconds` to every clip-relative evidence timestamp before displaying original-video time. Do not rewrite unrelated durations, counts, or non-evidence time values. Use `manifest.sourceHasAudio`, `manifest.analyzedHasAudio`, and `manifest.warnings` to qualify sound claims.
6. On failure, surface `stage`, `category`, `message`, and `suggestedAction`. For `clarification_required` or `invalid_time_range`, use `clarificationPrompt` and wait for a new request. Ask the returned `confirmationPrompt` only after technical retries are exhausted.
7. While active, read stderr lines prefixed with `[GVR_PROGRESS]` as compact JSON events. Translate real stage changes when useful. They are text status updates, not percentages, ETAs, or a native progress bar; do not guess progress when no event arrives.

## Safety and output

- Validate duration before API-key checks or uploads. Fully or partially out-of-range requests must obtain a new explicit range; never silently truncate.
- Source videos are never modified, moved, or deleted. `Audio Exclude` removes the upload candidate audio stream; `Include` retains available audio.
- No project document is written by default. `-OutputDirectory` creates a unique run directory containing `ANALYSIS.md`, `VIDEO_METADATA.json`, and `ANALYSIS_MANIFEST.json`.
- `GAME_SPEC.md` is optional and is created only when the user explicitly asks Codex to organize confirmed conclusions.
- API keys may come only from `GEMINI_API_KEY` or `config/config.local.json`; never ask a user to paste a key into chat.

## Profiles

| Profile | Model | Thinking |
|---|---|---|
| Economy | `gemini-3.7-flash` | low |
| Balanced (default) | `gemini-3.7-flash` | medium |
| Quality | `gemini-3.1-pro-preview` | high |

Unknown Profiles fail explicitly. Quota failures never downgrade Profile.

Read [Operations](references/operations.en.md) only for installation, troubleshooting, or advanced command details.
