param(
    [Parameter(Mandatory = $true)]
    [string]$InputPath,
    [Parameter(Mandatory = $true)]
    [string]$OutputDir,
    [string]$RegistryPath,
    [string]$RunId,
    [string]$Model = 'draft-writer',
    [string]$Seed = 'default',
    [string]$GeneratedAt
)

$ErrorActionPreference = 'Stop'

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
        generation_count = $null
        writing_temperature_min = $null
        writing_temperature_max = $null
    }

    foreach ($line in $lines) {
        if ($line -match '^\s*generation_count:\s*(.+)$') {
            $result.generation_count = [int]::Parse($Matches[1].Trim(), [System.Globalization.CultureInfo]::InvariantCulture)
            continue
        }

        if ($line -match '^\s*writing_temperature_min:\s*(.+)$') {
            $result.writing_temperature_min = [decimal]::Parse($Matches[1].Trim(), [System.Globalization.CultureInfo]::InvariantCulture)
            continue
        }

        if ($line -match '^\s*writing_temperature_max:\s*(.+)$') {
            $result.writing_temperature_max = [decimal]::Parse($Matches[1].Trim(), [System.Globalization.CultureInfo]::InvariantCulture)
            continue
        }
    }

    Assert-True -Condition ($result.generation_count -gt 0) -Message "Invalid generation_count in profile '$ProfilePath'"
    Assert-True -Condition ($null -ne $result.writing_temperature_min) -Message "Missing writing_temperature_min in profile '$ProfilePath'"
    Assert-True -Condition ($null -ne $result.writing_temperature_max) -Message "Missing writing_temperature_max in profile '$ProfilePath'"
    Assert-True -Condition ($result.writing_temperature_max -ge $result.writing_temperature_min) -Message "writing_temperature_max must be >= writing_temperature_min in '$ProfilePath'"

    return $result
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
for ($index = 0; $index -lt $orchestration.generation_count; $index++) {
    $temperature = Get-WritingTemperature -Index $index -GenerationCount $orchestration.generation_count -Minimum $orchestration.writing_temperature_min -Maximum $orchestration.writing_temperature_max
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
            model = $Model
            seed = $Seed
        }
    }

    $artifactPath = Join-Path $resolvedOutputDir ("variant-{0:d2}.json" -f ($index + 1))
    $artifact | ConvertTo-Json -Depth 10 | Set-Content -Path $artifactPath -Encoding UTF8
    $variants += $artifact
}

$variants | ConvertTo-Json -Depth 10
