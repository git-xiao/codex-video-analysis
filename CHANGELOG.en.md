# Change log

中文：[中文](CHANGELOG.md)

## 2.2.1 - 2026-09-03

### Added

- Added compact `[GVR_PROGRESS]` JSON stage events on stderr without mixing them into final stdout JSON.
- Video inspection, range validation, preprocessing, Gemini model validation, upload, file processing, generation, persistence, and cleanup report real start/completion states.
- FFprobe/FFmpeg and Gemini API waits emit real elapsedSeconds heartbeats about every 15 seconds; first-time tool installation reports only start/end while downloads retain existing tool output.

- Added a single-request, current-question video-analysis interface.
- Added `-Start`, `-End`, and `-Audio Include|Exclude`.
- Added optional `-OutputDirectory` for `ANALYSIS.md`, `VIDEO_METADATA.json`, and `ANALYSIS_MANIFEST.json`.
- Added recorded source-time offset, actual range, audio state, and selected Profile metadata.

### Changed

- Removed the default fixed two-pass, segmentation-fallback, global-synthesis, and `GAME_SPEC.md` output workflow.
- Changed Economy, Balanced, and Quality into single-call quality Profiles; Balanced is default.
- Valid sub-ranges are accurately clipped locally before upload; range errors are explicit and never silently truncated.
- Source audio is retained by default; Exclude removes the upload candidate audio stream.
- Replaced `-ProjectRoot` and `-AdditionalRequirements` with `-Question` and optional `-OutputDirectory`.

### Migration

- Replace old calls with `run.ps1 -VideoPath <path> -Question <question>`.
- Pass `-OutputDirectory` only when artifacts should be saved; runs no longer write project `docs/` by default.
- The old `gemini-pass1.ps1`, `gemini-pass2.ps1`, `split-video.ps1`, and `validate-output.ps1` are not workflow entrypoints.
