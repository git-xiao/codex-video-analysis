[CmdletBinding()]
param(
    [string]$ConfigPath = '',
    [switch]$Force
)

. (Join-Path $PSScriptRoot 'common.ps1')
if ([string]::IsNullOrWhiteSpace($ConfigPath)) { $ConfigPath = Join-Path (Get-GvrRoot) 'config\config.json' }
$config = Get-GvrConfig -ConfigPath $ConfigPath
$root = Get-GvrRoot
$toolsRoot = Join-Path $root 'tools'
$downloadRoot = Join-Path $toolsRoot '.cache'
$tempRoot = Join-Path ([IO.Path]::GetTempPath()) ("game-video-reverse-install-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null
New-Item -ItemType Directory -Path $toolsRoot -Force | Out-Null
New-Item -ItemType Directory -Path $downloadRoot -Force | Out-Null

function Receive-GvrFile {
    param([Parameter(Mandatory = $true)][string]$Uri, [Parameter(Mandatory = $true)][string]$OutFile)
    $curl = Get-Command 'curl.exe' -ErrorAction SilentlyContinue
    if ($curl) {
        $curlArgs = @('--fail','--location','--retry','5','--retry-delay','2','--retry-all-errors')
        if ((Test-Path -LiteralPath $OutFile -PathType Leaf) -and (Get-Item -LiteralPath $OutFile).Length -gt 0) {
            $curlArgs += @('--continue-at','-')
        }
        $curlArgs += @('--output',$OutFile,$Uri)
        & $curl.Source @curlArgs
        if ($LASTEXITCODE -ne 0) { throw "Download failed with curl exit code $LASTEXITCODE`: $Uri" }
        return
    }
    Invoke-WebRequest -UseBasicParsing -Uri $Uri -OutFile $OutFile
}

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $nodeVersion = [string]$config.tools.nodeVersion
    $nodeDir = Join-Path $toolsRoot 'node'
    if ($Force -or -not (Test-Path -LiteralPath (Join-Path $nodeDir 'node.exe'))) {
        $nodeFile = "node-v$nodeVersion-win-x64.zip"
        $nodeUrl = "https://nodejs.org/dist/v$nodeVersion/$nodeFile"
        $sumsUrl = "https://nodejs.org/dist/v$nodeVersion/SHASUMS256.txt"
        $nodeZip = Join-Path $tempRoot $nodeFile
        $sumsPath = Join-Path $tempRoot 'SHASUMS256.txt'
        Receive-GvrFile -Uri $nodeUrl -OutFile $nodeZip
        Receive-GvrFile -Uri $sumsUrl -OutFile $sumsPath
        $sumLine = Get-Content -LiteralPath $sumsPath | Where-Object { $_ -match ("\s" + [regex]::Escape($nodeFile) + '$') } | Select-Object -First 1
        if (-not $sumLine) { throw "Node checksum entry not found for $nodeFile" }
        $expected = ([regex]::Match($sumLine, '^[a-fA-F0-9]{64}')).Value.ToLowerInvariant()
        if ((Get-GvrSha256 $nodeZip) -ne $expected) { throw 'Node archive SHA-256 verification failed.' }
        $nodeExtract = Join-Path $tempRoot 'node-extract'
        Expand-Archive -LiteralPath $nodeZip -DestinationPath $nodeExtract -Force
        $nodeSource = Get-ChildItem -LiteralPath $nodeExtract -Directory | Select-Object -First 1
        if (Test-Path -LiteralPath $nodeDir) { Remove-Item -LiteralPath $nodeDir -Recurse -Force }
        Move-Item -LiteralPath $nodeSource.FullName -Destination $nodeDir
    }

    $ffmpegDir = Join-Path $toolsRoot 'ffmpeg'
    if ($Force -or -not (Test-Path -LiteralPath (Join-Path $ffmpegDir 'ffprobe.exe'))) {
        $ffmpegZip = Join-Path $downloadRoot 'ffmpeg-release-essentials.zip'
        $ffmpegSum = Join-Path $tempRoot 'ffmpeg.sha256'
        Receive-GvrFile -Uri ([string]$config.tools.ffmpegChecksumUrl) -OutFile $ffmpegSum
        $expected = ([regex]::Match((Get-Content -Raw -LiteralPath $ffmpegSum), '[a-fA-F0-9]{64}')).Value.ToLowerInvariant()
        $pinnedExpected = ([string]$config.tools.ffmpegExpectedSha256).ToLowerInvariant()
        if ($expected -ne $pinnedExpected) { throw 'Published FFmpeg checksum differs from the pinned resource manifest.' }
        $cachedArchiveValid = (Test-Path -LiteralPath $ffmpegZip -PathType Leaf) -and ((Get-GvrSha256 $ffmpegZip) -eq $expected)
        if (-not $cachedArchiveValid) { Receive-GvrFile -Uri ([string]$config.tools.ffmpegPackageUrl) -OutFile $ffmpegZip }
        if (-not $expected -or (Get-GvrSha256 $ffmpegZip) -ne $expected) {
            Remove-Item -LiteralPath $ffmpegZip -Force -ErrorAction SilentlyContinue
            throw 'FFmpeg archive SHA-256 verification failed; the cached archive was removed.'
        }
        $ffmpegExtract = Join-Path $tempRoot 'ffmpeg-extract'
        Expand-Archive -LiteralPath $ffmpegZip -DestinationPath $ffmpegExtract -Force
        $ffmpegExe = Get-ChildItem -LiteralPath $ffmpegExtract -Filter 'ffmpeg.exe' -Recurse | Select-Object -First 1
        $ffprobeExe = Get-ChildItem -LiteralPath $ffmpegExtract -Filter 'ffprobe.exe' -Recurse | Select-Object -First 1
        if (-not $ffmpegExe -or -not $ffprobeExe) { throw 'FFmpeg package does not contain ffmpeg.exe and ffprobe.exe.' }
        if (Test-Path -LiteralPath $ffmpegDir) { Remove-Item -LiteralPath $ffmpegDir -Recurse -Force }
        New-Item -ItemType Directory -Path $ffmpegDir -Force | Out-Null
        Copy-Item -LiteralPath $ffmpegExe.FullName -Destination (Join-Path $ffmpegDir 'ffmpeg.exe')
        Copy-Item -LiteralPath $ffprobeExe.FullName -Destination (Join-Path $ffmpegDir 'ffprobe.exe')
        Remove-Item -LiteralPath $ffmpegZip -Force
    }

    $genAiDir = Join-Path $toolsRoot 'genai'
    $genAiPackage = Join-Path $genAiDir 'node_modules\@google\genai\package.json'
    $installedVersion = $null
    if (Test-Path -LiteralPath $genAiPackage) { $installedVersion = (Get-Content -Raw -LiteralPath $genAiPackage | ConvertFrom-Json).version }
    if ($Force -or $installedVersion -ne [string]$config.tools.googleGenAiVersion) {
        if (Test-Path -LiteralPath $genAiDir) { Remove-Item -LiteralPath $genAiDir -Recurse -Force }
        New-Item -ItemType Directory -Path $genAiDir -Force | Out-Null
        $npm = Join-Path $nodeDir 'npm.cmd'
        $result = Invoke-GvrProcess -FilePath $npm -Arguments @('install', '--prefix', $genAiDir, '--package-lock=true', '--omit=dev', '--ignore-scripts', ("@google/genai@" + [string]$config.tools.googleGenAiVersion)) -WorkingDirectory $genAiDir -TimeoutSeconds 1200
        if ($result.ExitCode -ne 0) { throw "Google GenAI SDK local npm install failed: $($result.StdErr)" }
    }

    $resolved = Get-GvrToolPaths
    if (-not $resolved.Ready) { throw 'Tool installation finished but one or more executables are unresolved.' }
    [pscustomobject]@{ status = 'ready'; toolsRoot = $toolsRoot; nodeVersion = $config.tools.nodeVersion; googleGenAiVersion = $config.tools.googleGenAiVersion; ffmpegVersion = $config.tools.ffmpegVersion } | ConvertTo-Json
}
finally {
    if (Test-Path -LiteralPath $tempRoot) { Remove-Item -LiteralPath $tempRoot -Recurse -Force }
}
