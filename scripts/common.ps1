Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-GvrRoot { return (Split-Path -Parent $PSScriptRoot) }

function Get-GvrVersion {
    $path = Join-Path (Get-GvrRoot) 'VERSION'
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw 'VERSION file is missing.' }
    return (Get-Content -Raw -LiteralPath $path).Trim()
}

function Get-GvrConfig {
    param([string]$ConfigPath = (Join-Path (Get-GvrRoot) 'config\config.json'), [string]$Profile = '')
    if (-not (Test-Path -LiteralPath $ConfigPath -PathType Leaf)) { throw "Config file not found: $ConfigPath" }
    $config = Get-Content -Raw -LiteralPath $ConfigPath | ConvertFrom-Json
    if ($null -eq $config.gemini.profiles) { throw 'Config does not define Gemini analysis profiles.' }
    $selected = if ([string]::IsNullOrWhiteSpace($Profile)) { [string]$config.gemini.defaultProfile } else { $Profile.Trim() }
    if ([string]::IsNullOrWhiteSpace($selected)) { $selected = 'Balanced' }
    $property = @($config.gemini.profiles.PSObject.Properties | Where-Object { $_.Name -ieq $selected }) | Select-Object -First 1
    if ($null -eq $property) { throw "Unknown profile '$selected'. Available profiles: $($config.gemini.profiles.PSObject.Properties.Name -join ', ')." }
    if ([string]::IsNullOrWhiteSpace([string]$property.Value.model) -or [string]::IsNullOrWhiteSpace([string]$property.Value.thinking)) { throw "Profile '$($property.Name)' must define model and thinking." }
    $config.gemini | Add-Member -NotePropertyName selectedProfile -NotePropertyValue ([string]$property.Name) -Force
    $config.gemini | Add-Member -NotePropertyName selectedModel -NotePropertyValue ([string]$property.Value.model) -Force
    $config.gemini | Add-Member -NotePropertyName selectedThinking -NotePropertyValue ([string]$property.Value.thinking) -Force
    return $config
}

function ConvertTo-GvrTimestampSeconds {
    param([Parameter(Mandatory = $true)][string]$Value)
    $text = $Value.Trim()
    if ($text -match '^\d+(?:\.\d+)?$') { return [double]::Parse($text, [Globalization.CultureInfo]::InvariantCulture) }
    if ($text -match '^(\d+):(\d{2}(?:\.\d+)?)$') {
        $seconds = [double]::Parse($Matches[2], [Globalization.CultureInfo]::InvariantCulture)
        if ($seconds -ge 60) { throw "Invalid timestamp '$Value'. Seconds must be less than 60." }
        return ([double]$Matches[1] * 60) + $seconds
    }
    if ($text -match '^(\d+):(\d{2}):(\d{2}(?:\.\d+)?)$') {
        $minutes = [int]$Matches[2]; $seconds = [double]::Parse($Matches[3], [Globalization.CultureInfo]::InvariantCulture)
        if ($minutes -ge 60 -or $seconds -ge 60) { throw "Invalid timestamp '$Value'. Minutes and seconds must be less than 60." }
        return ([double]$Matches[1] * 3600) + ($minutes * 60) + $seconds
    }
    throw "Invalid timestamp '$Value'. Use seconds, MM:SS, or HH:MM:SS."
}

function Format-GvrTimestamp {
    param([Parameter(Mandatory = $true)][double]$Seconds)
    $span = [TimeSpan]::FromSeconds([Math]::Max(0, $Seconds))
    if ($span.TotalHours -ge 1) { return ('{0:D2}:{1:D2}:{2:D2}.{3:D3}' -f [int][Math]::Floor($span.TotalHours), $span.Minutes, $span.Seconds, $span.Milliseconds) }
    return ('{0:D2}:{1:D2}.{2:D3}' -f [int][Math]::Floor($span.TotalMinutes), $span.Seconds, $span.Milliseconds)
}

function ConvertTo-GvrInvariantNumber { param([double]$Value) return [string]::Format([Globalization.CultureInfo]::InvariantCulture, '{0:0.###}', $Value) }

function Get-GvrApiKey {
    $key = [Environment]::GetEnvironmentVariable('GEMINI_API_KEY', 'Process')
    if (-not [string]::IsNullOrWhiteSpace($key)) { return $key.Trim() }
    $localPath = Join-Path (Get-GvrRoot) 'config\config.local.json'
    if (Test-Path -LiteralPath $localPath -PathType Leaf) {
        $local = Get-Content -Raw -LiteralPath $localPath | ConvertFrom-Json
        if ($local.PSObject.Properties.Name -contains 'geminiApiKey' -and -not [string]::IsNullOrWhiteSpace([string]$local.geminiApiKey)) { return ([string]$local.geminiApiKey).Trim() }
    }
    throw 'Gemini API key is missing. Set GEMINI_API_KEY for this PowerShell session or fill config/config.local.json. Do not paste the key into chat.'
}

function ConvertTo-GvrArgument {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Value)
    if ($Value -notmatch '[\s"]') { return $Value }
    return '"' + (($Value -replace '(\\*)"', '$1$1\"') -replace '(\\+)$', '$1$1') + '"'
}

function Write-GvrProgress {
    param(
        [Parameter(Mandatory = $true)][string]$Stage,
        [Parameter(Mandatory = $true)][ValidateSet('started','waiting','completed','failed')][string]$State,
        [Parameter(Mandatory = $true)][string]$Message,
        [double]$ElapsedSeconds = 0
    )
    $event = [ordered]@{
        stage = $Stage
        state = $State
        message = $Message
        elapsedSeconds = [Math]::Round([Math]::Max(0, $ElapsedSeconds), 1)
    }
    [Console]::Error.WriteLine('[GVR_PROGRESS]' + ($event | ConvertTo-Json -Compress))
}

function Invoke-GvrProcess {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath,
        [string[]]$Arguments = @(),
        [string]$WorkingDirectory = (Get-Location).Path,
        [hashtable]$Environment = @{},
        [int]$TimeoutSeconds = 600,
        [switch]$ForwardProgress,
        [string]$ProgressStage = '',
        [string]$ProgressMessage = '',
        [int]$HeartbeatSeconds = 15
    )
    $info = New-Object System.Diagnostics.ProcessStartInfo
    $info.FileName = $FilePath; $info.Arguments = (($Arguments | ForEach-Object { ConvertTo-GvrArgument ([string]$_) }) -join ' '); $info.WorkingDirectory = $WorkingDirectory
    $info.UseShellExecute = $false; $info.RedirectStandardOutput = $true; $info.RedirectStandardError = $true; $info.CreateNoWindow = $true
    $info.StandardOutputEncoding = [Text.Encoding]::UTF8; $info.StandardErrorEncoding = [Text.Encoding]::UTF8
    foreach ($name in $Environment.Keys) { $info.EnvironmentVariables[[string]$name] = [string]$Environment[$name] }
    $process = New-Object System.Diagnostics.Process; $process.StartInfo = $info
    if (-not $process.Start()) { throw "Failed to start: $FilePath" }
    $startedAt = Get-Date
    $lastProgressAt = $startedAt
    $progressSecrets = @()
    $processApiKey = $Environment['GEMINI_API_KEY']
    if (-not [string]::IsNullOrWhiteSpace([string]$processApiKey)) { $progressSecrets = @([string]$processApiKey) }
    $stdoutTask = $process.StandardOutput.ReadToEndAsync()
    $stderrLines = New-Object Collections.Generic.List[string]
    $stderrTask = $process.StandardError.ReadLineAsync()
    $timedOut = $false
    $timeoutDrainDeadline = $null
    while ($true) {
        $now = Get-Date
        $elapsed = ($now - $startedAt).TotalSeconds
        if ($timedOut -and $timeoutDrainDeadline -and $now -ge $timeoutDrainDeadline) { break }
        if (-not $process.HasExited) {
            if (-not [string]::IsNullOrWhiteSpace($ProgressStage) -and $HeartbeatSeconds -gt 0 -and ($now - $lastProgressAt).TotalSeconds -ge $HeartbeatSeconds) {
                Write-GvrProgress -Stage $ProgressStage -State 'waiting' -Message $ProgressMessage -ElapsedSeconds $elapsed
                $lastProgressAt = $now
            }
            if (-not $timedOut -and $elapsed -ge $TimeoutSeconds) {
                $timedOut = $true
                $timeoutDrainDeadline = $now.AddSeconds(2)
                try { $process.Kill() } catch { }
            }
        }
        if ($stderrTask.IsCompleted) {
            $line = $stderrTask.Result
            if ($null -ne $line) {
                if ($line.StartsWith('[GVR_PROGRESS]', [StringComparison]::Ordinal)) {
                    $lastProgressAt = Get-Date
                    if ($ForwardProgress) { [Console]::Error.WriteLine((Protect-GvrSensitiveText -Text $line -Secret $progressSecrets)) }
                    else { $stderrLines.Add($line) }
                } else {
                    $stderrLines.Add($line)
                }
                $stderrTask = $process.StandardError.ReadLineAsync()
                continue
            }
            if ($process.HasExited) { break }
            $stderrTask = $process.StandardError.ReadLineAsync()
        }
        Start-Sleep -Milliseconds 100
    }
    if ($timedOut) {
        try { $process.WaitForExit(2000) | Out-Null } catch { }
        throw "Process timed out after $TimeoutSeconds seconds: $FilePath"
    }
    $process.WaitForExit()
    return [pscustomobject]@{ ExitCode = $process.ExitCode; StdOut = $stdoutTask.Result; StdErr = ($stderrLines -join [Environment]::NewLine) }
}

function Get-GvrToolPaths {
    $root = Get-GvrRoot
    $ffmpeg = Join-Path $root 'tools\ffmpeg\ffmpeg.exe'
    $ffprobe = Join-Path $root 'tools\ffmpeg\ffprobe.exe'
    $node = Join-Path $root 'tools\node\node.exe'
    $package = Join-Path $root 'tools\genai\node_modules\@google\genai\package.json'
    if (-not (Test-Path -LiteralPath $package -PathType Leaf)) {
        return [pscustomobject]@{ Ffmpeg = $ffmpeg; Ffprobe = $ffprobe; Node = $node; GenAiPackage = $null; Ready = $false }
    }
    $ready = (Test-Path -LiteralPath $ffmpeg -PathType Leaf) -and
             (Test-Path -LiteralPath $ffprobe -PathType Leaf) -and
             (Test-Path -LiteralPath $node -PathType Leaf) -and
             (Test-Path -LiteralPath $package -PathType Leaf)
    return [pscustomobject]@{ Ffmpeg = $ffmpeg; Ffprobe = $ffprobe; Node = $node; GenAiPackage = $package; Ready = $ready }
}

function ConvertFrom-GvrRate {
    param([string]$Rate)
    if ([string]::IsNullOrWhiteSpace($Rate) -or $Rate -eq '0/0') { return 0.0 }
    if ($Rate -match '^(-?\d+(?:\.\d+)?)/(\d+(?:\.\d+)?)$') {
        $denominator = [double]$Matches[2]
        if ($denominator -eq 0) { return 0.0 }
        return [Math]::Round(([double]$Matches[1] / $denominator), 3)
    }
    return [double]$Rate
}

function Test-GvrTransientFailure {
    param([string]$Text)
    return $Text -match '(?i)(429|rate.?limit|resource.?exhausted|temporar|timeout|timed out|ECONNRESET|ETIMEDOUT|502|503|504|service unavailable|network)'
}

function Protect-GvrSensitiveText {
    param([string]$Text, [string[]]$Secret = @())
    $safe = [string]$Text
    foreach ($value in $Secret) {
        if (-not [string]::IsNullOrWhiteSpace($value)) { $safe = $safe.Replace($value, '[REDACTED]') }
    }
    $safe = $safe -replace '(?i)(GEMINI_API_KEY\s*[=:]\s*)[^\s,;]+', '$1[REDACTED]'
    $safe = $safe -replace '(?i)(Authorization\s*[=:]\s*Bearer\s+)[^\s,;]+', '$1[REDACTED]'
    $safe = $safe -replace 'AIza[0-9A-Za-z_-]{20,}', '[REDACTED]'
    return $safe.Trim()
}

function Test-GvrInputLimitFailure {
    param([string]$Text)
    return $Text -match '(?i)(413|payload too large|file too large|input.*too large|context.*limit|token.*limit|exceeds.*limit|video.*duration)'
}
function Get-GvrFailureClassification {
    param([Parameter(Mandatory = $true)][string]$Text)
    $category = 'unknown'
    $automaticRetry = $false
    $action = 'Review the detailed error, correct the problem, and run again.'
    if ($Text -match '(?i)(quota[^\r\n]*(exceed|insufficient|limit)|insufficient[^\r\n]*quota|billing|credit[^\r\n]*(exhaust|insufficient))') {
        $category = 'quota_exhausted'; $action = 'Check Gemini API quota, billing, and model allowance; retry after quota is available.'
    } elseif ($Text -match '(?i)(401|403|unauthori[sz]ed|forbidden|invalid[^\r\n]*api[^\r\n]*key|api[^\r\n]*key[^\r\n]*(invalid|missing|expired)|authentication|API key is missing)') {
        $category = 'authentication'; $action = 'Check GEMINI_API_KEY or config/config.local.json; never paste the key into chat.'
    } elseif (Test-GvrInputLimitFailure $Text) {
        $category = 'input_limit'; $action = 'Choose a shorter time range or a smaller source video, then run the request again.'
    } elseif ($Text -match '(?i)(timeout|timed out|ETIMEDOUT)') {
        $category = 'timeout'; $automaticRetry = $true; $action = 'A confirmed retry is allowed; if timeouts continue, check the network.'
    } elseif ($Text -match '(?i)(429|rate.?limit|resource.?exhausted)') {
        $category = 'rate_limited'; $automaticRetry = $true; $action = 'Wait for the rate-limit window to recover, then confirm another retry.'
    } elseif ($Text -match '(?i)(ECONNRESET|ENOTFOUND|network|connection[^\r\n]*(reset|closed|failed)|socket|DNS)') {
        $category = 'network'; $automaticRetry = $true; $action = 'Check the network connection, then confirm another retry.'
    } elseif ($Text -match '(?i)(502|503|504|service unavailable|temporar[^\r\n]*unavailable)') {
        $category = 'service_unavailable'; $automaticRetry = $true; $action = 'Gemini is temporarily unavailable; confirm another retry later.'
    } elseif ($Text -match '(?i)(unknown profile|does not define.*profile|profile.*must define)') {
        $category = 'configuration'; $action = 'Use -Profile Economy, Balanced, or Quality. Omit -Profile to use Balanced.'
    } elseif ($Text -match '(?i)(model[^\r\n]*(not found|unsupported|invalid)|thinking[^\r\n]*(unsupported|invalid)|invalid[^\r\n]*(argument|config))') {
        $category = 'configuration'; $action = 'Check model, thinking, and parameter settings in config/config.json.'
    } elseif ($Text -match '(?i)(video file not found|no video stream|invalid data found when processing input|moov atom not found|unsupported[^\r\n]*video)') {
        $category = 'invalid_video'; $action = 'Check that the path points to a readable, supported video file.'
    } elseif ($Text -match '(?i)(output[^\r\n]*(missing|required|short|empty)|does not contain|returned invalid JSON)') {
        $category = 'invalid_output'; $action = 'Gemini output is invalid; inspect the report and adjust the question or model.'
    } elseif ($Text -match '(?i)(ffmpeg|ffprobe|bundled tools|tool installation)') {
        $category = 'tooling'; $action = 'Check or rerun scripts/install-tools.ps1.'
    }
    return [pscustomobject]@{ category=$category; automaticRetry=$automaticRetry; suggestedAction=$action }
}
function Get-GvrSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}
