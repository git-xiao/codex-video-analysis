[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$VideoPath,
    [string]$ConfigPath = ''
)

. (Join-Path $PSScriptRoot 'common.ps1')
if ([string]::IsNullOrWhiteSpace($ConfigPath)) { $ConfigPath = Join-Path (Get-GvrRoot) 'config\config.json' }
$resolvedVideo = (Resolve-Path -LiteralPath $VideoPath -ErrorAction Stop).Path
if (-not (Test-Path -LiteralPath $resolvedVideo -PathType Leaf)) { throw "Video file not found: $VideoPath" }
$tools = Get-GvrToolPaths
if (-not (Test-Path -LiteralPath $tools.Ffprobe -PathType Leaf)) { throw 'Bundled ffprobe is missing. Run scripts/install-tools.ps1.' }
$result = Invoke-GvrProcess -FilePath $tools.Ffprobe -Arguments @('-v','error','-print_format','json','-show_format','-show_streams',$resolvedVideo) -TimeoutSeconds 120 -ProgressStage 'video_inspection' -ProgressMessage 'Still inspecting source video.'
if ($result.ExitCode -ne 0) { throw "ffprobe failed: $($result.StdErr)" }
$probe = $result.StdOut | ConvertFrom-Json
$video = $probe.streams | Where-Object { $_.codec_type -eq 'video' } | Select-Object -First 1
if (-not $video) { throw 'No video stream was found.' }
$audio = @($probe.streams | Where-Object { $_.codec_type -eq 'audio' })
$rotation = 0
if ($video.PSObject.Properties.Name -contains 'tags' -and $video.tags -and $video.tags.PSObject.Properties.Name -contains 'rotate') {
    $rotation = [int]$video.tags.rotate
} elseif ($video.PSObject.Properties.Name -contains 'side_data_list' -and $video.side_data_list) {
    $rotationEntry = $video.side_data_list | Where-Object { $_.PSObject.Properties.Name -contains 'rotation' } | Select-Object -First 1
    if ($rotationEntry) { $rotation = [int]$rotationEntry.rotation }
}
$encodedWidth = [int]$video.width
$encodedHeight = [int]$video.height
$rotated = ([Math]::Abs($rotation) % 180) -eq 90
$displayWidth = if ($rotated) { $encodedHeight } else { $encodedWidth }
$displayHeight = if ($rotated) { $encodedWidth } else { $encodedHeight }
$fpsSource = if ($video.avg_frame_rate -and [string]$video.avg_frame_rate -ne '0/0') { [string]$video.avg_frame_rate } else { [string]$video.r_frame_rate }
$fps = ConvertFrom-GvrRate $fpsSource
$bitrate = 0
if ($video.PSObject.Properties.Name -contains 'bit_rate' -and $video.bit_rate) { $bitrate = [int64]$video.bit_rate }
elseif ($probe.format.PSObject.Properties.Name -contains 'bit_rate' -and $probe.format.bit_rate) { $bitrate = [int64]$probe.format.bit_rate }
$reasons = New-Object Collections.Generic.List[string]
$config = Get-GvrConfig -ConfigPath $ConfigPath
if ($displayWidth -gt [int]$config.video.maxWidth) { $reasons.Add('display width exceeds maxWidth') }
if ($fps -gt ([double]$config.video.maxFps + 0.01)) { $reasons.Add('FPS exceeds maxFps') }
if ([string]$video.codec_name -notin @('h264','avc1')) { $reasons.Add('video codec is not H.264') }
if ([string]$video.pix_fmt -ne [string]$config.video.pixelFormat) { $reasons.Add('pixel format is not the configured compatibility format') }
if ($bitrate -gt ([int64]$config.video.maxBitrateKbps * 1000)) { $reasons.Add('bitrate exceeds configured maximum') }

[pscustomobject]@{
    filePath = $resolvedVideo
    fileSizeBytes = (Get-Item -LiteralPath $resolvedVideo).Length
    durationSeconds = [Math]::Round([double]$probe.format.duration, 3)
    encodedWidth = $encodedWidth
    encodedHeight = $encodedHeight
    displayWidth = $displayWidth
    displayHeight = $displayHeight
    rotation = $rotation
    displayAspectRatio = [string]$video.display_aspect_ratio
    fps = $fps
    codec = [string]$video.codec_name
    pixelFormat = [string]$video.pix_fmt
    bitrate = $bitrate
    hasAudio = ($audio.Count -gt 0)
    audioStreamCount = $audio.Count
    needsPreprocessing = ($reasons.Count -gt 0)
    preprocessingReasons = @($reasons)
} | ConvertTo-Json -Depth 5
