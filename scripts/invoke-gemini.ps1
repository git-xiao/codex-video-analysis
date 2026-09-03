[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$PromptPath,
    [string[]]$InputPath = @(),
    [Parameter(Mandatory = $true)][string]$OutputPath,
    [Parameter(Mandatory = $true)][string]$Model,
    [string]$Stage = 'gemini_api',
    [ValidateSet('minimal','low','medium','high')][string]$Thinking = 'medium',
    [Parameter(Mandatory = $true)][string]$WorkDirectory,
    [Parameter(Mandatory = $true)][string]$UploadCachePath,
    [int]$MaxRetries = 2,
    [int]$DelaySeconds = 5,
    [int]$TimeoutMinutes = 45
)

. (Join-Path $PSScriptRoot 'common.ps1')
$tools = Get-GvrToolPaths
if (-not $tools.Ready) { throw 'Bundled Node, Google GenAI SDK, or FFmpeg tools are missing. Run scripts/install-tools.ps1.' }
if ($Model -eq 'gemini-3.7-flash' -and $Thinking -eq 'minimal') {
    throw 'Model gemini-3.7-flash does not support thinking level minimal. Use low, medium, or high.'
}
$apiKey = Get-GvrApiKey
$WorkDirectory = [IO.Path]::GetFullPath($WorkDirectory)
$UploadCachePath = [IO.Path]::GetFullPath($UploadCachePath)
New-Item -ItemType Directory -Path $WorkDirectory -Force | Out-Null
$resolvedPrompt = (Resolve-Path -LiteralPath $PromptPath -ErrorAction Stop).Path
$resolvedInputs = @($InputPath | ForEach-Object { (Resolve-Path -LiteralPath $_ -ErrorAction Stop).Path })
$jobPath = Join-Path $WorkDirectory 'gemini-api-job.json'
$job = [ordered]@{
    action = 'generate'
    model = $Model
    thinking = $Thinking
    promptPath = $resolvedPrompt
    inputPaths = $resolvedInputs
    uploadCachePath = $UploadCachePath
    pollSeconds = 5
}
$job | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $jobPath -Encoding UTF8
$apiScript = Join-Path $PSScriptRoot 'gemini-api.mjs'

$attempt = 0
$lastError = ''
while ($attempt -le $MaxRetries) {
    $result = $null
    $attemptStartedAt = Get-Date
    Write-GvrProgress -Stage $Stage -State 'started' -Message ("Starting Gemini API attempt {0} of {1}." -f ($attempt + 1), ($MaxRetries + 1)) -ElapsedSeconds 0
    try {
        $result = Invoke-GvrProcess -FilePath $tools.Node -Arguments @($apiScript, $jobPath) -WorkingDirectory $WorkDirectory -Environment @{
            GEMINI_API_KEY = $apiKey
            NO_COLOR = '1'
        } -TimeoutSeconds ($TimeoutMinutes * 60) -ForwardProgress
    } catch {
        $lastError = $_.Exception.Message
    }
    $combined = if ($result) { ($result.StdErr + "`n" + $result.StdOut).Trim() } else { $lastError }
    if ($result -and $result.ExitCode -eq 0) {
        try {
            $payload = $result.StdOut | ConvertFrom-Json
            $response = [string]$payload.response
            if (-not [string]::IsNullOrWhiteSpace($response)) {
                $response = $response.Trim()
                if ($response -match '(?s)^```(?:markdown|md)?\s*(.*?)\s*```$') { $response = $Matches[1].Trim() }
                $outputParent = Split-Path -Parent $OutputPath
                New-Item -ItemType Directory -Path $outputParent -Force | Out-Null
                Set-Content -LiteralPath $OutputPath -Value $response -Encoding UTF8
                Write-GvrProgress -Stage $Stage -State 'completed' -Message 'Gemini API analysis response received.' -ElapsedSeconds ((Get-Date) - $attemptStartedAt).TotalSeconds
                [pscustomobject]@{
                    outputPath = (Resolve-Path -LiteralPath $OutputPath).Path
                    model = $Model
                    thinking = $Thinking
                    attempts = ($attempt + 1)
                    interactionId = $payload.interactionId
                    usage = $payload.usage
                } | ConvertTo-Json -Depth 8
                exit 0
            }
            $lastError = 'Gemini API returned an empty response.'
        } catch {
            $lastError = "Gemini API returned invalid JSON: $($_.Exception.Message). Output: $combined"
        }
    } elseif ($result) {
        $lastError = "Gemini API process exited with code $($result.ExitCode): $combined"
    }

    $lastError = Protect-GvrSensitiveText -Text $lastError -Secret @($apiKey)
    if ($lastError.Length -gt 12000) { $lastError = $lastError.Substring(0, 12000) + "`n[TRUNCATED]" }
    $classification = Get-GvrFailureClassification -Text $lastError
    $retryable = ($lastError -match 'empty response') -or [bool]$classification.automaticRetry
    if (-not $retryable -or $attempt -ge $MaxRetries) { break }
    Write-GvrProgress -Stage $Stage -State 'waiting' -Message ("Retrying after {0} failure in {1} seconds ({2}/{3})." -f $classification.category, $DelaySeconds, ($attempt + 1), $MaxRetries) -ElapsedSeconds ((Get-Date) - $attemptStartedAt).TotalSeconds
    Start-Sleep -Seconds $DelaySeconds
    $attempt++
}
$classification = Get-GvrFailureClassification -Text $lastError
$failure = [ordered]@{
    schemaVersion = 1
    status = 'failed'
    stage = $Stage
    category = [string]$classification.category
    message = $lastError
    attempts = ($attempt + 1)
    automaticRetriesUsed = $attempt
    maxAutomaticRetries = $MaxRetries
    retryableAfterConfirmation = [bool]$classification.automaticRetry
    suggestedAction = [string]$classification.suggestedAction
}
throw ('GVR_ERROR_JSON:' + ($failure | ConvertTo-Json -Compress -Depth 6))
