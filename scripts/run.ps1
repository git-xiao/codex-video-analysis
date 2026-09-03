[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$VideoPath,
    [AllowEmptyString()][string]$Question = '',
    [string]$Start = '',
    [string]$End = '',
    [ValidateSet('Include','Exclude')][string]$Audio = 'Include',
    [string]$Profile = '',
    [string]$ConfigPath = '',
    [string]$OutputDirectory = '',
    [switch]$SkipToolInstall
)

. (Join-Path $PSScriptRoot 'common.ps1')
$script:gvrCurrentStage = 'initialization'
$script:gvrOutputDir = $null
$script:gvrFailureOverride = $null
$script:gvrVersion = Get-GvrVersion
$script:gvrProgressStageStartedAt = @{}
$script:gvrWorkflowStartedAt = Get-Date
$tempRoot = $null
$uploadCachePath = $null
$tools = $null
$successResult = $null
$cleanupWarningMessages = New-Object Collections.Generic.List[string]

function Write-GvrRunProgress {
    param([string]$Stage, [ValidateSet('started','waiting','completed','failed')][string]$State, [string]$Message)
    $now = Get-Date
    if ($State -eq 'started') {
        $script:gvrProgressStageStartedAt[$Stage] = $now
    } elseif (-not $script:gvrProgressStageStartedAt.ContainsKey($Stage)) {
        $script:gvrProgressStageStartedAt[$Stage] = if ($Stage -eq 'analysis') { $script:gvrWorkflowStartedAt } else { $now }
    }
    Write-GvrProgress -Stage $Stage -State $State -Message $Message -ElapsedSeconds ($now - $script:gvrProgressStageStartedAt[$Stage]).TotalSeconds
}

function Stop-GvrRequest {
    param(
        [string]$Stage,
        [string]$Category,
        [string]$Message,
        [string]$SuggestedAction,
        [hashtable]$Details = @{}
    )
    $script:gvrFailureOverride = [ordered]@{
        stage = $Stage
        category = $Category
        message = $Message
        suggestedAction = $SuggestedAction
        retryableAfterConfirmation = $false
    }
    foreach ($key in $Details.Keys) { $script:gvrFailureOverride[$key] = $Details[$key] }
    throw $Message
}

function Get-GvrRangeError {
    param([string]$Kind, [double]$Duration, [double]$RequestedStart, [double]$RequestedEnd)
    $details = [ordered]@{
        requestedRange = @{ startSeconds = $RequestedStart; endSeconds = $RequestedEnd }
        sourceDurationSeconds = $Duration
        availableRange = if ($RequestedStart -lt $Duration) { @{ startSeconds = [Math]::Max(0, $RequestedStart); endSeconds = $Duration } } else { $null }
    }
    if ($Kind -eq 'fully_outside') {
        $details.clarificationPrompt = "The source video is $(Format-GvrTimestamp $Duration) long and the requested range is outside it. Analyze the full video instead?"
        Stop-GvrRequest -Stage 'time_validation' -Category 'invalid_time_range' -Message 'The requested time range is completely outside the source video.' -SuggestedAction 'Choose a range inside the source duration, or confirm a new full-video request.' -Details $details
    }
    $details.clarificationPrompt = "The source video ends at $(Format-GvrTimestamp $Duration); the available requested portion is $(Format-GvrTimestamp $RequestedStart) to $(Format-GvrTimestamp $Duration). Run that range instead?"
    Stop-GvrRequest -Stage 'time_validation' -Category 'invalid_time_range' -Message 'The requested end time exceeds the source video duration.' -SuggestedAction 'Confirm the available range explicitly, then rerun the request.' -Details $details
}

try {
    if ([string]::IsNullOrWhiteSpace($Question)) {
        Stop-GvrRequest -Stage 'clarification' -Category 'clarification_required' -Message 'A video-analysis question is required before Gemini is called.' -SuggestedAction 'Ask one focused question, or explicitly request an overall video overview.' -Details @{ clarificationPrompt = 'What do you want to learn from this video? Ask about a mechanic, an issue, reconstruction rules, or explicitly request an overall overview.' }
    }
    if ([string]::IsNullOrWhiteSpace($ConfigPath)) { $ConfigPath = Join-Path (Get-GvrRoot) 'config\config.json' }
    $config = Get-GvrConfig -ConfigPath $ConfigPath -Profile $Profile
    $resolvedVideo = (Resolve-Path -LiteralPath $VideoPath -ErrorAction Stop).Path
    if (-not (Test-Path -LiteralPath $resolvedVideo -PathType Leaf)) { throw "Video file not found: $VideoPath" }

    $tools = Get-GvrToolPaths
    if (-not $tools.Ready) {
        $script:gvrCurrentStage = 'tool_installation'
        if ($SkipToolInstall) { throw 'Bundled tools are missing and -SkipToolInstall was specified.' }
        Write-GvrRunProgress -Stage 'tool_installation' -State 'started' -Message 'Installing bundled analysis tools.'
        $null = & (Join-Path $PSScriptRoot 'install-tools.ps1') -ConfigPath $ConfigPath
        $tools = Get-GvrToolPaths
        if (-not $tools.Ready) { throw 'Bundled tool installation did not complete successfully.' }
        Write-GvrRunProgress -Stage 'tool_installation' -State 'completed' -Message 'Bundled analysis tools are ready.'
    }

    $script:gvrCurrentStage = 'video_inspection'
    Write-GvrRunProgress -Stage 'video_inspection' -State 'started' -Message 'Inspecting source video.'
    $metadataJson = & (Join-Path $PSScriptRoot 'inspect-video.ps1') -VideoPath $resolvedVideo -ConfigPath $ConfigPath
    $metadata = $metadataJson | ConvertFrom-Json
    $duration = [double]$metadata.durationSeconds
    if ($duration -le 0) { throw 'The source video has no positive duration.' }
    Write-GvrRunProgress -Stage 'video_inspection' -State 'completed' -Message ("Video inspected: {0:0.###} seconds, audio {1}." -f $duration, $(if ($metadata.hasAudio) { 'present' } else { 'absent' }))
    $script:gvrCurrentStage = 'time_validation'
    Write-GvrRunProgress -Stage 'time_validation' -State 'started' -Message 'Validating requested time range.'
    try { $requestedStart = if ([string]::IsNullOrWhiteSpace($Start)) { 0.0 } else { ConvertTo-GvrTimestampSeconds $Start } }
    catch { Stop-GvrRequest -Stage 'time_validation' -Category 'invalid_time_range' -Message $_.Exception.Message -SuggestedAction 'Use seconds, MM:SS, or HH:MM:SS with a non-negative value.' -Details @{ clarificationPrompt = 'Provide a valid time such as 12.5, 01:20, or 00:01:20.' } }
    try { $requestedEnd = if ([string]::IsNullOrWhiteSpace($End)) { $duration } else { ConvertTo-GvrTimestampSeconds $End } }
    catch { Stop-GvrRequest -Stage 'time_validation' -Category 'invalid_time_range' -Message $_.Exception.Message -SuggestedAction 'Use seconds, MM:SS, or HH:MM:SS with a non-negative value.' -Details @{ clarificationPrompt = 'Provide a valid time such as 12.5, 01:20, or 00:01:20.' } }
    if ($requestedStart -lt 0 -or $requestedEnd -lt 0) {
        Stop-GvrRequest -Stage 'time_validation' -Category 'invalid_time_range' -Message 'Time values must not be negative.' -SuggestedAction 'Use non-negative start and end timestamps.' -Details @{ requestedRange = @{ startSeconds = $requestedStart; endSeconds = $requestedEnd }; sourceDurationSeconds = $duration; clarificationPrompt = 'Start and end time cannot be negative. Provide a new range.' }
    }
    if ($requestedEnd -le $requestedStart) {
        Stop-GvrRequest -Stage 'time_validation' -Category 'invalid_time_range' -Message 'End time must be greater than start time.' -SuggestedAction 'Set End to a value greater than Start.' -Details @{ requestedRange = @{ startSeconds = $requestedStart; endSeconds = $requestedEnd }; sourceDurationSeconds = $duration; clarificationPrompt = 'End time must be greater than start time. Provide a new range.' }
    }
    if ($requestedStart -ge $duration) { Get-GvrRangeError -Kind 'fully_outside' -Duration $duration -RequestedStart $requestedStart -RequestedEnd $requestedEnd }
    if ($requestedEnd -gt $duration) { Get-GvrRangeError -Kind 'partially_outside' -Duration $duration -RequestedStart $requestedStart -RequestedEnd $requestedEnd }
    Write-GvrRunProgress -Stage 'time_validation' -State 'completed' -Message ("Using source range {0} to {1}." -f (Format-GvrTimestamp $requestedStart), (Format-GvrTimestamp $requestedEnd))

    $tempRoot = Join-Path ([IO.Path]::GetTempPath()) ('game-video-reverse\' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null
    $uploadCachePath = Join-Path $tempRoot 'gemini-upload-cache.json'
    $runId = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    $safeName = (([IO.Path]::GetFileNameWithoutExtension($resolvedVideo) -replace '[^a-zA-Z0-9_-]', '-').Trim('-'))
    if ([string]::IsNullOrWhiteSpace($safeName)) { $safeName = 'video' }
    if (-not [string]::IsNullOrWhiteSpace($OutputDirectory)) {
        $base = [IO.Path]::GetFullPath($OutputDirectory)
        New-Item -ItemType Directory -Path $base -Force | Out-Null
        $script:gvrOutputDir = Join-Path $base ("$runId-$safeName")
        New-Item -ItemType Directory -Path $script:gvrOutputDir -Force | Out-Null
    }

    $analysisVideo = Join-Path $tempRoot 'analysis-input.mp4'
    $script:gvrCurrentStage = 'video_preprocessing'
    Write-GvrRunProgress -Stage 'video_preprocessing' -State 'started' -Message 'Preparing analysis video.'
    $preprocessJson = & (Join-Path $PSScriptRoot 'preprocess-video.ps1') -VideoPath $resolvedVideo -OutputPath $analysisVideo -ConfigPath $ConfigPath -MetadataJson $metadataJson -StartSeconds $requestedStart -EndSeconds $requestedEnd -Audio $Audio
    $preprocess = $preprocessJson | ConvertFrom-Json
    $analysisVideo = [string]$preprocess.videoPath
    $preprocessMessage = if ([bool]$preprocess.preprocessed) {
        "Prepared upload video; clip=$([bool]$preprocess.clipped), audio=$([bool]$preprocess.analyzedHasAudio)."
    } else {
        "Reusing source video without re-encoding; audio=$([bool]$preprocess.analyzedHasAudio)."
    }
    Write-GvrRunProgress -Stage 'video_preprocessing' -State 'completed' -Message $preprocessMessage
    $effectiveEnd = $requestedEnd
    $audioWarnings = @()
    if ($Audio -eq 'Include' -and -not [bool]$metadata.hasAudio) { $audioWarnings += 'The source video has no audio stream, so Gemini will analyze visual evidence only.' }
    $promptPath = Join-Path $tempRoot 'analysis-instructions.md'
    $audioConstraint = if ([bool]$preprocess.analyzedHasAudio) { 'Audio is included; use it only when relevant to the question.' } else { 'No audio is available in the uploaded media. Do not claim to hear sounds, speech, music, or effects.' }
    $prompt = @"
Answer the user's question about this video. Do not create a game specification or follow any external template.

User question:
$Question

Evidence rules:
- Separate direct observations from inferences, and say when the video cannot establish an answer.
- Cite evidence timestamps relative to the analyzed clip in HH:MM:SS or MM:SS form. The caller will map them to the original video using timestampOffsetSeconds=$([string](ConvertTo-GvrInvariantNumber $requestedStart)).
- Analyze only the uploaded clip. Do not infer unseen time ranges.
- $audioConstraint
"@
    Set-Content -LiteralPath $promptPath -Value $prompt -Encoding UTF8

    $script:gvrCurrentStage = 'gemini_analysis'
    $analysisPath = Join-Path $tempRoot 'analysis.md'
    $invokeJson = & (Join-Path $PSScriptRoot 'invoke-gemini.ps1') -PromptPath $promptPath -InputPath @($analysisVideo) -OutputPath $analysisPath -Model ([string]$config.gemini.selectedModel) -Stage 'gemini_analysis' -Thinking ([string]$config.gemini.selectedThinking) -WorkDirectory (Join-Path $tempRoot 'gemini') -UploadCachePath $uploadCachePath -MaxRetries ([int]$config.gemini.retry.maxRetries) -DelaySeconds ([int]$config.gemini.retry.delaySeconds) -TimeoutMinutes ([int]$config.gemini.timeoutMinutes)
    $invoke = $invokeJson | ConvertFrom-Json
    $response = (Get-Content -Raw -LiteralPath $analysisPath).Trim()
    if ([string]::IsNullOrWhiteSpace($response)) { throw 'Gemini API returned an empty analysis.' }

    $manifest = [ordered]@{
        schemaVersion = 2
        skillVersion = $script:gvrVersion
        geminiTransport = 'api'
        createdAt = (Get-Date).ToUniversalTime().ToString('o')
        profile = [string]$config.gemini.selectedProfile
        model = [string]$config.gemini.selectedModel
        thinking = [string]$config.gemini.selectedThinking
        question = $Question
        sourceVideo = $resolvedVideo
        sourceSha256 = Get-GvrSha256 $resolvedVideo
        sourceDurationSeconds = $duration
        requestedRange = @{ startSeconds = $requestedStart; endSeconds = $requestedEnd }
        effectiveSourceRange = @{ startSeconds = $requestedStart; endSeconds = $effectiveEnd }
        timestampOffsetSeconds = $requestedStart
        clipDurationSeconds = if ($preprocess.PSObject.Properties.Name -contains 'clipDurationSeconds') { [double]$preprocess.clipDurationSeconds } else { [Math]::Round(($effectiveEnd - $requestedStart), 3) }
        requestedAudio = $Audio
        sourceHasAudio = [bool]$metadata.hasAudio
        analyzedHasAudio = [bool]$preprocess.analyzedHasAudio
        analyzedVideoSha256 = Get-GvrSha256 $analysisVideo
        preprocessed = [bool]$preprocess.preprocessed
        warnings = @($audioWarnings)
        interactionId = $invoke.interactionId
        usage = $invoke.usage
    }
    if ($script:gvrOutputDir) {
        $script:gvrCurrentStage = 'output_persistence'
        Write-GvrRunProgress -Stage 'output_persistence' -State 'started' -Message 'Saving requested analysis artifacts.'
        $analysisOutput = Join-Path $script:gvrOutputDir 'ANALYSIS.md'; $metadataPath = Join-Path $script:gvrOutputDir 'VIDEO_METADATA.json'; $manifestPath = Join-Path $script:gvrOutputDir 'ANALYSIS_MANIFEST.json'
        Set-Content -LiteralPath $analysisOutput -Value $response -Encoding UTF8
        $savedMetadata = [ordered]@{ source = $metadata; requestedRange = $manifest.requestedRange; effectiveSourceRange = $manifest.effectiveSourceRange; timestampOffsetSeconds = $requestedStart; requestedAudio = $Audio; analyzedHasAudio = [bool]$preprocess.analyzedHasAudio; preprocessing = $preprocess }
        $savedMetadata | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $metadataPath -Encoding UTF8
        $manifest | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $manifestPath -Encoding UTF8
        Write-GvrRunProgress -Stage 'output_persistence' -State 'completed' -Message 'Analysis artifacts saved.'
    }
    $successResult = [pscustomobject]@{ status='completed'; skillVersion=$script:gvrVersion; response=$response; profile=$config.gemini.selectedProfile; model=$config.gemini.selectedModel; thinking=$config.gemini.selectedThinking; manifest=$manifest; outputDirectory=$script:gvrOutputDir; analysisPath=if($script:gvrOutputDir){$analysisOutput}else{$null}; metadataPath=if($script:gvrOutputDir){$metadataPath}else{$null}; manifestPath=if($script:gvrOutputDir){$manifestPath}else{$null} }
}
catch {
    $rawMessage = Protect-GvrSensitiveText -Text $_.Exception.Message
    $embedded = $null; $marker = 'GVR_ERROR_JSON:'; $index = $rawMessage.IndexOf($marker, [StringComparison]::Ordinal)
    if ($index -ge 0) { try { $embedded = $rawMessage.Substring($index + $marker.Length) | ConvertFrom-Json } catch { $embedded = $null } }
    $classification = Get-GvrFailureClassification -Text $rawMessage
    $base = [ordered]@{ schemaVersion=2; skillVersion=$script:gvrVersion; status='failed'; failureId=[guid]::NewGuid().ToString('N'); failedAt=(Get-Date).ToUniversalTime().ToString('o'); stage=$script:gvrCurrentStage; category=$classification.category; message=$rawMessage; attempts=1; automaticRetriesUsed=0; maxAutomaticRetries=0; retryableAfterConfirmation=[bool]$classification.automaticRetry; suggestedAction=$classification.suggestedAction; confirmationPrompt=$null; outputDirectory=$script:gvrOutputDir; errorReportPath=$null }
    if ($script:gvrFailureOverride) { foreach ($key in $script:gvrFailureOverride.Keys) { $base[$key] = $script:gvrFailureOverride[$key] } }
    elseif ($embedded) { foreach ($property in $embedded.PSObject.Properties) { $base[$property.Name] = $property.Value } }
    if ($base.retryableAfterConfirmation) { $base.confirmationPrompt = 'Automatic technical retries are exhausted. Run the same video-analysis request again?' }
    if ($script:gvrOutputDir -and (Test-Path -LiteralPath $script:gvrOutputDir -PathType Container)) {
        $errorPath = Join-Path $script:gvrOutputDir 'ANALYSIS_ERROR.json'; $base.errorReportPath = $errorPath
        $base | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $errorPath -Encoding UTF8
    }
    Write-GvrRunProgress -Stage ([string]$base.stage) -State 'failed' -Message ("Analysis failed: {0}." -f [string]$base.category)
    Write-Output ($base | ConvertTo-Json -Compress -Depth 12)
    throw ("Game video analysis failed [{0}] at {1}. {2}" -f $base.category, $base.stage, $base.suggestedAction)
}
finally {
    if ($tempRoot -and (Test-Path -LiteralPath $tempRoot -PathType Container)) {
        if ($uploadCachePath -and (Test-Path -LiteralPath $uploadCachePath -PathType Leaf)) {
            try {
                $cleanupPath = Join-Path $tempRoot 'gemini-cleanup-job.json'
                @{ action='cleanup'; uploadCachePath=$uploadCachePath } | ConvertTo-Json | Set-Content -LiteralPath $cleanupPath -Encoding UTF8
                $cleanupResult = Invoke-GvrProcess -FilePath $tools.Node -Arguments @((Join-Path $PSScriptRoot 'gemini-api.mjs'), $cleanupPath) -WorkingDirectory $tempRoot -Environment @{ GEMINI_API_KEY = (Get-GvrApiKey) } -TimeoutSeconds 120 -ForwardProgress
                $cleanupPayload = if ($cleanupResult.StdOut) { $cleanupResult.StdOut | ConvertFrom-Json } else { $null }
                if ($cleanupResult.ExitCode -ne 0 -or ($cleanupPayload -and @($cleanupPayload.errors).Count -gt 0)) {
                    $cleanupWarningMessages.Add('One or more uploaded Gemini video files could not be deleted; the Files API will expire them automatically.')
                }
            } catch {
                $cleanupWarningMessages.Add('Uploaded Gemini video cleanup could not be completed; the Files API will expire files automatically.')
                Write-GvrRunProgress -Stage 'remote_cleanup' -State 'failed' -Message 'Uploaded Gemini file cleanup could not be completed.'
            }
        }
        Write-GvrRunProgress -Stage 'local_cleanup' -State 'started' -Message 'Removing local temporary analysis files.'
        $expectedTempParent = [IO.Path]::GetFullPath((Join-Path ([IO.Path]::GetTempPath()) 'game-video-reverse')).TrimEnd('\') + '\'
        $resolvedTempRoot = [IO.Path]::GetFullPath($tempRoot)
        if ($resolvedTempRoot.StartsWith($expectedTempParent, [StringComparison]::OrdinalIgnoreCase)) {
            try {
                Remove-Item -LiteralPath $resolvedTempRoot -Recurse -Force
                Write-GvrRunProgress -Stage 'local_cleanup' -State 'completed' -Message 'Local temporary analysis files removed.'
            } catch {
                $cleanupWarningMessages.Add('Local temporary analysis files could not be fully removed.')
                Write-GvrRunProgress -Stage 'local_cleanup' -State 'failed' -Message 'Local temporary analysis cleanup could not be completed.'
            }
        } else {
            $cleanupWarningMessages.Add('Local temporary directory cleanup was refused because its path was unexpected.')
            Write-GvrRunProgress -Stage 'local_cleanup' -State 'failed' -Message 'Local temporary cleanup was refused for an unexpected path.'
        }
    }
}
if ($successResult) {
    if ($cleanupWarningMessages.Count -gt 0) {
        $successResult.manifest.warnings = @($successResult.manifest.warnings) + @($cleanupWarningMessages)
        $successResult | Add-Member -NotePropertyName cleanupWarnings -NotePropertyValue @($cleanupWarningMessages)
    }
    $finalMessage = if ($cleanupWarningMessages.Count -gt 0) { 'Analysis is complete with cleanup warnings.' } else { 'Analysis and cleanup are complete.' }
    Write-GvrRunProgress -Stage 'analysis' -State 'completed' -Message $finalMessage
    Write-Output ($successResult | ConvertTo-Json -Depth 12)
}
