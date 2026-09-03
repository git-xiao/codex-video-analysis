# Video Analysis

中文：[中文](README.md)

A Windows Codex Skill that answers the current question about a local video through the Gemini API. It does not default to game reconstruction, specification generation, or project modification.

## Use

```text
Analyze D:\Videos\game.mp4 from 01:20 to 02:45: how are targets selected?
Analyze D:\Videos\game.mp4 with audio: how do attack sounds relate to hits?
Use Quality to analyze the overall flow of D:\Videos\game.mp4.
```

If the user only says “analyze the video” without a goal, the Skill asks one focused question. It performs an overall overview only when explicitly requested.

```powershell
& .\scripts\run.ps1 -VideoPath 'D:\Videos\game.mp4' -Question 'How are targets selected?' -Start '01:20' -End '02:45' -Audio Include -Profile Balanced
```

Times accept seconds (including decimals), `MM:SS`, or `HH:MM:SS`. A valid sub-range is accurately clipped locally before upload. Gemini evidence timestamps are clip-relative; add `manifest.timestampOffsetSeconds` before showing original-video time. Fully out-of-range, partially out-of-range, and invalid ranges return structured clarification instead of silently truncating or calling Gemini.

## Audio

`-Audio Include` is the default and retains available source audio. `-Audio Exclude` removes audio from the upload candidate. If the source has no audio, `manifest.sourceHasAudio=false` and warnings make that explicit; do not claim sound, dialogue, music, or effects were analyzed.

For a sound-dependent question, inspect first and ask whether visual-only analysis is useful if no audio stream exists.

## Profiles

| Profile | Model | Thinking | Typical use |
|---|---|---|---|
| Economy | `gemini-3.7-flash` | low | Screening |
| Balanced (default) | `gemini-3.7-flash` | medium | Most questions |
| Quality | `gemini-3.1-pro-preview` | high | Complex or reconstruction-ready evidence |

Profile names are case-insensitive. Unknown names fail explicitly, and quota failures never downgrade the selected Profile.

## Output and progress

stdout contains only the final success or failure JSON, preserving `ConvertFrom-Json` callers. A successful result has one `response` field plus `manifest`. Pass `-OutputDirectory` only to save a unique run directory with `ANALYSIS.md`, `VIDEO_METADATA.json`, and `ANALYSIS_MANIFEST.json`.

stderr can emit `[GVR_PROGRESS]{...}` events with real stages and elapsed time. FFprobe/FFmpeg and Gemini API waits emit heartbeats about every 15 seconds; first-time tool installation reports only start/end while downloads retain existing tool output. Events are not percentages, ETAs, or a native progress bar.

`GAME_SPEC.md` is not a default artifact. Create it only when the user explicitly asks Codex to organize confirmed conclusions.

## API key, runtime, and migration

The key comes from process-local `GEMINI_API_KEY` or `config/config.local.json`; never paste it into chat or commit it. The first run installs pinned Node.js, the official Google GenAI SDK, and FFmpeg under `tools/`; no Gemini CLI or system PATH is required.

The repository remains at `E:\codex-skills\game-video-reverse`; the installed Skill directory is `C:\Users\SweetGame\.agents\skills\video-analysis`. Rename the old `$game-video-reverse` installation path instead of keeping both names; use `$video-analysis` in current invocations.

## License and sources

Repository code is MIT licensed. Google GenAI SDK is Apache-2.0; Node.js uses its project license; the gyan.dev essentials FFmpeg build is GPLv3. See [Third-party notices](THIRD_PARTY_NOTICES.en.md) for pinned versions, sources, and checksums.

References: [Gemini 3.7 Flash](https://ai.google.dev/gemini-api/docs/models/gemini-3.7-flash), [Video understanding and Files API](https://ai.google.dev/gemini-api/docs/video-understanding), [Gemini Thinking](https://ai.google.dev/gemini-api/docs/thinking), [FFmpeg Windows builds](https://ffmpeg.org/download.html).

Version history: [CHANGELOG.en.md](CHANGELOG.en.md). Current version: [VERSION](VERSION).
