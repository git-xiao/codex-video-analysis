[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$VideoPath,
    [Parameter(Mandatory = $true)][string]$OutputPath,
    [string]$ConfigPath = '',
    [string]$MetadataJson,
    [double]$StartSeconds = 0,
    [double]$EndSeconds = -1,
    [ValidateSet('Include','Exclude')][string]$Audio = 'Include'
)

. (Join-Path $PSScriptRoot 'common.ps1')
if ([string]::IsNullOrWhiteSpace($ConfigPath)) { $ConfigPath = Join-Path (Get-GvrRoot) 'config\config.json' }
$tools = Get-GvrToolPaths
if (-not (Test-Path -LiteralPath $tools.Ffmpeg -PathType Leaf)) { throw 'Bundled ffmpeg is missing. Run scripts/install-tools.ps1.' }
$config = Get-GvrConfig -ConfigPath $ConfigPath
$metadata = if ($MetadataJson) { $MetadataJson | ConvertFrom-Json } else { (& (Join-Path $PSScriptRoot 'inspect-video.ps1') -VideoPath $VideoPath -ConfigPath $ConfigPath) | ConvertFrom-Json }
$source = (Resolve-Path -LiteralPath $metadata.filePath).Path
if ($EndSeconds -lt 0) { $EndSeconds = [double]$metadata.durationSeconds }
if ($StartSeconds -lt 0 -or $EndSeconds -le $StartSeconds) { throw 'Preprocessing received an invalid effective time range.' }
if ($StartSeconds -ge [double]$metadata.durationSeconds) { throw 'Preprocessing start time is outside the source video duration.' }
if ($EndSeconds -gt [double]$metadata.durationSeconds) { throw 'Preprocessing end time exceeds the source video duration.' }
$clipRequested = ($StartSeconds -gt 0.0005) -or (($EndSeconds - [double]$metadata.durationSeconds) -lt -0.0005)
$needsOutput = $clipRequested -or [bool]$metadata.needsPreprocessing -or ($Audio -eq 'Exclude' -and [bool]$metadata.hasAudio)
if (-not $needsOutput) {
    [pscustomobject]@{ videoPath = $source; preprocessed = $false; clipped = $false; requestedAudio = $Audio; sourceHasAudio = [bool]$metadata.hasAudio; analyzedHasAudio = [bool]$metadata.hasAudio; reasons = @() } | ConvertTo-Json
    exit 0
}

$absoluteOutput = [IO.Path]::GetFullPath($OutputPath)
if ([string]::Equals($source, $absoluteOutput, [StringComparison]::OrdinalIgnoreCase)) { throw 'Preprocessing output path must not be the source video.' }
New-Item -ItemType Directory -Path (Split-Path -Parent $absoluteOutput) -Force | Out-Null
$targetWidth = [Math]::Min([int]$config.video.maxWidth, [int]$metadata.displayWidth)
$bitrate = if ($targetWidth -le 540) { [int]$config.video.bitrate.width540 } else { [int]$config.video.bitrate.width720 }
$filters = "scale='min($targetWidth,iw)':-2"
if ([double]$metadata.fps -gt ([double]$config.video.maxFps + 0.01)) { $filters += ",fps=$($config.video.maxFps)" }
$arguments = @('-hide_banner','-loglevel','error','-y')
if ($clipRequested) { $arguments += @('-ss',(ConvertTo-GvrInvariantNumber $StartSeconds)) }
$arguments += @('-i',$source)
if ($clipRequested) { $arguments += @('-t',(ConvertTo-GvrInvariantNumber ($EndSeconds - $StartSeconds))) }
$arguments += @('-map','0:v:0','-vf',$filters,'-c:v','libx264','-pix_fmt',[string]$config.video.pixelFormat,'-b:v',("${bitrate}k"),'-maxrate',("${bitrate}k"),'-bufsize',("$($bitrate * 2)k"),'-movflags','+faststart')
if ($Audio -eq 'Exclude') { $arguments += '-an' } elseif ([bool]$metadata.hasAudio) { $arguments += @('-map','0:a?','-c:a','aac','-b:a','96k') }
$arguments += $absoluteOutput
$result = Invoke-GvrProcess -FilePath $tools.Ffmpeg -Arguments $arguments -TimeoutSeconds ([Math]::Max(600, [int][Math]::Ceiling(($EndSeconds - $StartSeconds) * 3))) -ProgressStage 'video_preprocessing' -ProgressMessage 'Still preparing analysis video.'
if ($result.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $absoluteOutput -PathType Leaf)) { throw "FFmpeg preprocessing failed: $($result.StdErr)" }
$outputMetadata = (& (Join-Path $PSScriptRoot 'inspect-video.ps1') -VideoPath $absoluteOutput -ConfigPath $ConfigPath) | ConvertFrom-Json
[pscustomobject]@{
    videoPath = (Resolve-Path -LiteralPath $absoluteOutput).Path
    preprocessed = $true
    clipped = $clipRequested
    requestedAudio = $Audio
    sourceHasAudio = [bool]$metadata.hasAudio
    analyzedHasAudio = [bool]$outputMetadata.hasAudio
    clipDurationSeconds = [Math]::Round([double]$outputMetadata.durationSeconds, 3)
    reasons = @($metadata.preprocessingReasons)
    targetWidth = $targetWidth
    targetBitrateKbps = $bitrate
} | ConvertTo-Json -Depth 5
