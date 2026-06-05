param(
    [Parameter(Mandatory = $true)]
    [string]$InputPath,
    [Parameter(Mandatory = $true)]
    [string]$OutputDir,
    [string]$RegistryPath,
    [string]$RunId,
    [string]$Model,
    [string]$Seed = 'default',
    [string]$GeneratedAt
)

$ErrorActionPreference = 'Stop'
$GlobalDefaultModel = 'GPT-4.1 mini'

function Assert-True {
    param(
        [bool]$Condition,
        [string]$Message
    )

    if (-not $Condition) {
        throw $Message
    }
}

function Get-RegistryProfiles {
    param([string]$Path)

    $lines = Get-Content -Path $Path
    $profiles = @{}
    $inProfiles = $false
    $currentProfileId = $null

    foreach ($line in $lines) {
        if ($line -match '^profiles:\s*$') {
            $inProfiles = $true
            continue
        }

        if (-not $inProfiles) {
            continue
        }

        if ($line -match '^\S') {
            break
        }

        if ($line -match '^  - id:\s*(.+)$') {
            $currentProfileId = $Matches[1].Trim()
            continue
        }

        if ($line -match '^    config:\s*(.+)$' -and -not [string]::IsNullOrWhiteSpace($currentProfileId)) {
            $profiles[$currentProfileId] = $Matches[1].Trim()
        }
    }

    return $profiles
}

function Get-ProfileOrchestration {
    param([string]$ProfilePath)

    $lines = Get-Content -Path $ProfilePath
    $result = [ordered]@{
        candidate_count = $null
        generation_temperature_min = $null
        generation_temperature_max = $null
    }

    foreach ($line in $lines) {
        if ($line -match '^\s*generation_count:\s*(.+)$') {
            if ($null -eq $result.candidate_count) {
                $result.candidate_count = [int]::Parse($Matches[1].Trim(), [System.Globalization.CultureInfo]::InvariantCulture)
            }
            continue
        }

        if ($line -match '^\s*candidate_count:\s*(.+)$') {
            $result.candidate_count = [int]::Parse($Matches[1].Trim(), [System.Globalization.CultureInfo]::InvariantCulture)
            continue
        }

        if ($line -match '^\s*writing_temperature_min:\s*(.+)$') {
            if ($null -eq $result.generation_temperature_min) {
                $result.generation_temperature_min = [decimal]::Parse($Matches[1].Trim(), [System.Globalization.CultureInfo]::InvariantCulture)
            }
            continue
        }

        if ($line -match '^\s*generation_temperature_min:\s*(.+)$') {
            $result.generation_temperature_min = [decimal]::Parse($Matches[1].Trim(), [System.Globalization.CultureInfo]::InvariantCulture)
            continue
        }

        if ($line -match '^\s*writing_temperature_max:\s*(.+)$') {
            if ($null -eq $result.generation_temperature_max) {
                $result.generation_temperature_max = [decimal]::Parse($Matches[1].Trim(), [System.Globalization.CultureInfo]::InvariantCulture)
            }
            continue
        }

        if ($line -match '^\s*generation_temperature_max:\s*(.+)$') {
            $result.generation_temperature_max = [decimal]::Parse($Matches[1].Trim(), [System.Globalization.CultureInfo]::InvariantCulture)
            continue
        }
    }

    Assert-True -Condition ($result.candidate_count -gt 0) -Message "Invalid candidate_count (legacy alias: generation_count) in profile '$ProfilePath'"
    Assert-True -Condition ($null -ne $result.generation_temperature_min) -Message "Missing generation_temperature_min (legacy alias: writing_temperature_min) in profile '$ProfilePath'"
    Assert-True -Condition ($null -ne $result.generation_temperature_max) -Message "Missing generation_temperature_max (legacy alias: writing_temperature_max) in profile '$ProfilePath'"
    Assert-True -Condition ($result.generation_temperature_max -ge $result.generation_temperature_min) -Message "generation_temperature_max must be >= generation_temperature_min in '$ProfilePath'"

    return $result
}

function Get-ProfileModelRouting {
    param([string]$ProfilePath)

    $lines = Get-Content -Path $ProfilePath
    $result = [ordered]@{
        default_model = $null
        stage_models = @{}
    }

    $inModelRouting = $false
    $inStageModels = $false

    foreach ($line in $lines) {
        if ($line -match '^model_routing:\s*$') {
            $inModelRouting = $true
            $inStageModels = $false
            continue
        }

        if (-not $inModelRouting) {
            continue
        }

        if ($line -match '^\S') {
            break
        }

        if ($line -match '^\s{2}default_model:\s*(.+)$') {
            $result.default_model = $Matches[1].Trim()
            continue
        }

        if ($line -match '^\s{2}stage_models:\s*$') {
            $inStageModels = $true
            continue
        }

        if ($inStageModels -and $line -match '^\s{4}([a-z0-9-]+):\s*(.+)$') {
            $result.stage_models[$Matches[1].Trim()] = $Matches[2].Trim()
            continue
        }

        if ($line -match '^\s{2}[A-Za-z_]+:\s*.*$' -and $line -notmatch '^\s{2}(default_model|stage_models):') {
            $inStageModels = $false
        }
    }

    return $result
}

function Resolve-ModelForStage {
    param(
        [string]$ExplicitModel,
        [hashtable]$StageModels,
        [string]$DefaultModel,
        [string]$StageId,
        [string]$FallbackModel
    )

    if (-not [string]::IsNullOrWhiteSpace($ExplicitModel)) {
        return $ExplicitModel.Trim()
    }

    if ($null -ne $StageModels -and $StageModels.ContainsKey($StageId)) {
        $stageModel = [string]$StageModels[$StageId]
        if (-not [string]::IsNullOrWhiteSpace($stageModel)) {
            return $stageModel.Trim()
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($DefaultModel)) {
        return $DefaultModel.Trim()
    }

    return $FallbackModel
}

function Get-WritingTemperature {
    param(
        [int]$Index,
        [int]$GenerationCount,
        [decimal]$Minimum,
        [decimal]$Maximum
    )

    if ($GenerationCount -eq 1) {
        return [double]$Minimum
    }

    $step = ($Maximum - $Minimum) / [decimal]($GenerationCount - 1)
    return [double]($Minimum + ($step * [decimal]$Index))
}

$resolvedInputPath = Resolve-Path -Path $InputPath -ErrorAction Stop
$repoRoot = Split-Path -Parent $PSScriptRoot

if ([string]::IsNullOrWhiteSpace($RegistryPath)) {
    $RegistryPath = Join-Path $repoRoot 'registry.yaml'
}

$resolvedRegistryPath = Resolve-Path -Path $RegistryPath -ErrorAction Stop
$input = Get-Content -Raw -Path $resolvedInputPath | ConvertFrom-Json

Assert-True -Condition (-not [string]::IsNullOrWhiteSpace([string]$input.profile_id)) -Message 'Input must include profile_id'

$profiles = Get-RegistryProfiles -Path $resolvedRegistryPath
Assert-True -Condition $profiles.ContainsKey($input.profile_id) -Message "Unknown profile_id '$($input.profile_id)'"

$profilePath = Join-Path $repoRoot $profiles[$input.profile_id]
$orchestration = Get-ProfileOrchestration -ProfilePath $profilePath
$modelRouting = Get-ProfileModelRouting -ProfilePath $profilePath
$resolvedModel = Resolve-ModelForStage -ExplicitModel $Model -StageModels $modelRouting.stage_models -DefaultModel $modelRouting.default_model -StageId 'draft-writer' -FallbackModel $GlobalDefaultModel

if ([string]::IsNullOrWhiteSpace($GeneratedAt)) {
    $GeneratedAt = [DateTime]::UtcNow.ToString('o')
}

if ([string]::IsNullOrWhiteSpace($RunId)) {
    $workId = if (-not [string]::IsNullOrWhiteSpace([string]$input.work_id)) { [string]$input.work_id } else { 'work-item' }
    $RunId = "$workId-writer-sweep"
}

$null = New-Item -ItemType Directory -Path $OutputDir -Force
$resolvedOutputDir = Resolve-Path -Path $OutputDir -ErrorAction Stop

$variants = @()
for ($index = 0; $index -lt $orchestration.candidate_count; $index++) {
    $temperature = Get-WritingTemperature -Index $index -GenerationCount $orchestration.candidate_count -Minimum $orchestration.generation_temperature_min -Maximum $orchestration.generation_temperature_max
    $variantId = "$RunId-variant-$('{0:d2}' -f ($index + 1))"

    $outputText = "[generated draft variant {0} | temp={1}] {2}" -f ($index + 1), ([string]::Format([System.Globalization.CultureInfo]::InvariantCulture, '{0:0.####}', $temperature)), ([string]$input.central_task)
    $tokenCount = ([regex]::Matches($outputText, '\p{L}+[\p{L}\p{M}\p{N}-]*')).Count

    $artifact = [ordered]@{
        run_id = $RunId
        variant_id = $variantId
        index = $index
        writing_temperature = $temperature
        output_text = $outputText
        token_count = $tokenCount
        metadata = [ordered]@{
            timestamp = $GeneratedAt
            model = $resolvedModel
            seed = $Seed
        }
    }

    $artifactPath = Join-Path $resolvedOutputDir ("variant-{0:d2}.json" -f ($index + 1))
    $artifact | ConvertTo-Json -Depth 10 | Set-Content -Path $artifactPath -Encoding UTF8
    $variants += $artifact
}

$variants | ConvertTo-Json -Depth 10
