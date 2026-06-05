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

function Get-SingleMatchValue {
    param(
        [string[]]$Lines,
        [string]$Pattern,
        [string]$Label
    )

    foreach ($line in $Lines) {
        if ($line -match $Pattern) {
            return $Matches[1].Trim()
        }
    }

    throw "Missing $Label"
}

function Get-RegistryData {
    param([string]$RegistryPath)

    $lines = Get-Content -Path $RegistryPath
    $registryVersion = Get-SingleMatchValue -Lines $lines -Pattern '^registry_version:\s*(.+)$' -Label 'registry_version'

    $section = ''
    $agentIds = @()
    $contractPaths = @()
    $profileMap = @{}

    foreach ($line in $lines) {
        if ($line -match '^agents:\s*$') {
            $section = 'agents'
            continue
        }

        if ($line -match '^profiles:\s*$') {
            $section = 'profiles'
            continue
        }

        if ($section -eq 'agents' -and $line -match '^  - id:\s*(.+)$') {
            $agentIds += $Matches[1].Trim()
            continue
        }

        if ($section -eq 'agents' -and $line -match '^    contract:\s*(.+)$') {
            $contractPaths += $Matches[1].Trim()
            continue
        }

        if ($section -eq 'profiles' -and $line -match '^  - id:\s*(.+)$') {
            $currentProfileId = $Matches[1].Trim()
            continue
        }

        if ($section -eq 'profiles' -and $line -match '^    config:\s*(.+)$') {
            $profileMap[$currentProfileId] = $Matches[1].Trim()
            continue
        }
    }

    return [pscustomobject]@{
        Version = $registryVersion
        AgentIds = $agentIds
        ContractPaths = $contractPaths
        Profiles = $profileMap
    }
}

function Get-ProfileData {
    param([string]$ProfilePath)

    $lines = Get-Content -Path $ProfilePath
    $requiredWorkContext = @()
    $requiredReviewers = @()
    $generationCount = $null
    $candidateCount = $null
    $shortlistCount = $null
    $selectionCount = $null
    $writingTemperatureMin = $null
    $generationTemperatureMin = $null
    $writingTemperatureMax = $null
    $generationTemperatureMax = $null
    $editorialTemperature = $null
    $reviewTemperature = $null
    $captureContext = $false
    $captureReviewers = $false
    $modelRoutingDeclared = $false
    $defaultModel = $null
    $stageModels = @{}
    $captureStageModels = $false

    foreach ($line in $lines) {
        if ($line -match '^\s*generation_count:\s*(.+)$') {
            $generationCount = $Matches[1].Trim()
            continue
        }

        if ($line -match '^\s*candidate_count:\s*(.+)$') {
            $candidateCount = $Matches[1].Trim()
            continue
        }

        if ($line -match '^\s*shortlist_count:\s*(.+)$') {
            $shortlistCount = $Matches[1].Trim()
            continue
        }

        if ($line -match '^\s*selection_count:\s*(.+)$') {
            $selectionCount = $Matches[1].Trim()
            continue
        }

        if ($line -match '^\s*writing_temperature_min:\s*(.+)$') {
            $writingTemperatureMin = $Matches[1].Trim()
            continue
        }

        if ($line -match '^\s*generation_temperature_min:\s*(.+)$') {
            $generationTemperatureMin = $Matches[1].Trim()
            continue
        }

        if ($line -match '^\s*writing_temperature_max:\s*(.+)$') {
            $writingTemperatureMax = $Matches[1].Trim()
            continue
        }

        if ($line -match '^\s*generation_temperature_max:\s*(.+)$') {
            $generationTemperatureMax = $Matches[1].Trim()
            continue
        }

        if ($line -match '^\s*editorial_temperature:\s*(.+)$') {
            $editorialTemperature = $Matches[1].Trim()
            continue
        }

        if ($line -match '^\s*review_temperature:\s*(.+)$') {
            $reviewTemperature = $Matches[1].Trim()
            continue
        }

        if ($line -match '^model_routing:\s*$') {
            $modelRoutingDeclared = $true
            $captureStageModels = $false
            continue
        }

        if ($modelRoutingDeclared -and $line -match '^\s{2}default_model:\s*(.+)$') {
            $defaultModel = $Matches[1].Trim()
            continue
        }

        if ($modelRoutingDeclared -and $line -match '^\s{2}stage_models:\s*$') {
            $captureStageModels = $true
            continue
        }

        if ($captureStageModels -and $line -match '^\s{4}([a-z0-9-]+):\s*(.+)$') {
            $stageModels[$Matches[1].Trim()] = $Matches[2].Trim()
            continue
        }

        if ($modelRoutingDeclared -and $line -match '^\S' -and $line -notmatch '^model_routing:\s*$') {
            $captureStageModels = $false
        }

        if ($line -match '^required_work_context:\s*$') {
            $captureContext = $true
            $captureReviewers = $false
            continue
        }

        if ($line -match '^\s+required_reviewers:\s*$') {
            $captureReviewers = $true
            $captureContext = $false
            continue
        }

        if ($captureContext) {
            if ($line -match '^\s*-\s*(.+)$') {
                $requiredWorkContext += $Matches[1].Trim()
                continue
            }

            if ($line -match '^[A-Za-z_]+:\s*.*$') {
                $captureContext = $false
            }
        }

        if ($captureReviewers) {
            if ($line -match '^\s*-\s*(.+)$') {
                $requiredReviewers += $Matches[1].Trim()
                continue
            }

            if ($line -match '^\S' -or $line -match '^\s{2}[A-Za-z_]+:\s*.*$') {
                $captureReviewers = $false
            }
        }
    }

    return [pscustomobject]@{
        RequiredWorkContext = $requiredWorkContext
        RequiredReviewers = $requiredReviewers
        GenerationCount = if (-not [string]::IsNullOrWhiteSpace($candidateCount)) { $candidateCount } else { $generationCount }
        ShortlistCount = if (-not [string]::IsNullOrWhiteSpace($selectionCount)) { $selectionCount } else { $shortlistCount }
        WritingTemperatureMin = if (-not [string]::IsNullOrWhiteSpace($generationTemperatureMin)) { $generationTemperatureMin } else { $writingTemperatureMin }
        WritingTemperatureMax = if (-not [string]::IsNullOrWhiteSpace($generationTemperatureMax)) { $generationTemperatureMax } else { $writingTemperatureMax }
        EditorialTemperature = if (-not [string]::IsNullOrWhiteSpace($reviewTemperature)) { $reviewTemperature } else { $editorialTemperature }
        ModelRoutingDeclared = $modelRoutingDeclared
        DefaultModel = $defaultModel
        StageModels = $stageModels
    }
}

function Get-PositiveIntegerField {
    param(
        [string]$Value,
        [string]$FieldName,
        [string]$ProfileId
    )

    Assert-True -Condition (-not [string]::IsNullOrWhiteSpace($Value)) -Message "Profile '$ProfileId' is missing required orchestration_v2 field '$FieldName'"

    $parsed = 0
    $isInteger = [int]::TryParse($Value, [ref]$parsed)
    Assert-True -Condition $isInteger -Message "Profile '$ProfileId' field '$FieldName' must be an integer"
    Assert-True -Condition ($parsed -gt 0) -Message "Profile '$ProfileId' field '$FieldName' must be greater than 0"

    return $parsed
}

function Get-NumericField {
    param(
        [string]$Value,
        [string]$FieldName,
        [string]$ProfileId
    )

    Assert-True -Condition (-not [string]::IsNullOrWhiteSpace($Value)) -Message "Profile '$ProfileId' is missing required orchestration_v2 field '$FieldName'"

    $parsed = 0.0
    $isNumber = [double]::TryParse($Value, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$parsed)
    Assert-True -Condition $isNumber -Message "Profile '$ProfileId' field '$FieldName' must be numeric"

    return $parsed
}

function Test-FixtureAgainstProfile {
    param(
        [string]$FixturePath,
        [hashtable]$RegistryProfiles,
        [string]$RepoRoot,
        [string[]]$AgentIds
    )

    $fixture = Get-Content -Raw -Path $FixturePath | ConvertFrom-Json
    $profileId = $fixture.profile_id

    Assert-True -Condition $RegistryProfiles.ContainsKey($profileId) -Message "Fixture $(Split-Path -Leaf $FixturePath) references unknown profile '$profileId'"

    $profilePath = Join-Path $RepoRoot $RegistryProfiles[$profileId]
    $profileData = Get-ProfileData -ProfilePath $profilePath
    $fixtureFields = $fixture.PSObject.Properties.Name

    foreach ($field in $profileData.RequiredWorkContext) {
        Assert-True -Condition ($fixtureFields -contains $field) -Message "Fixture $(Split-Path -Leaf $FixturePath) is missing required field '$field' for profile '$profileId'"
        $value = $fixture.$field
        Assert-True -Condition (-not [string]::IsNullOrWhiteSpace([string]$value)) -Message "Fixture $(Split-Path -Leaf $FixturePath) has empty required field '$field'"
    }

    foreach ($reviewer in $profileData.RequiredReviewers) {
        Assert-True -Condition ($AgentIds -contains $reviewer) -Message "Profile '$profileId' references unknown reviewer '$reviewer'"
    }
}

$repoRoot = Split-Path -Parent $PSScriptRoot
$registryPath = Join-Path $repoRoot 'registry.yaml'
$agentsPath = Join-Path $repoRoot 'AGENTS.md'
$changelogPath = Join-Path $repoRoot 'CHANGELOG.md'
$fixturesPath = Join-Path $repoRoot 'tests\fixtures'
$powershellExe = if (Get-Command pwsh -ErrorAction SilentlyContinue) { 'pwsh' } else { 'powershell' }

Assert-True -Condition (Test-Path $registryPath) -Message 'registry.yaml not found'
Assert-True -Condition (Test-Path $agentsPath) -Message 'AGENTS.md not found'
Assert-True -Condition (Test-Path $changelogPath) -Message 'CHANGELOG.md not found'

$registryData = Get-RegistryData -RegistryPath $registryPath
$agentDocLines = Get-Content -Path $agentsPath
$changelogLines = Get-Content -Path $changelogPath

$agentVersion = Get-SingleMatchValue -Lines $agentDocLines -Pattern '^Version:\s*(.+)$' -Label 'AGENTS version'
$changelogVersion = Get-SingleMatchValue -Lines $changelogLines -Pattern '^##\s+([0-9]+\.[0-9]+\.[0-9]+)\s+-' -Label 'CHANGELOG version'

Assert-True -Condition ($registryData.Version -eq $agentVersion) -Message "Version mismatch: registry=$($registryData.Version) AGENTS=$agentVersion"
Assert-True -Condition ($registryData.Version -eq $changelogVersion) -Message "Version mismatch: registry=$($registryData.Version) CHANGELOG=$changelogVersion"

foreach ($contractPath in $registryData.ContractPaths) {
    $resolvedPath = Join-Path $repoRoot $contractPath
    Assert-True -Condition (Test-Path $resolvedPath) -Message "Missing contract file: $contractPath"
}

foreach ($profileEntry in $registryData.Profiles.GetEnumerator()) {
    $resolvedPath = Join-Path $repoRoot $profileEntry.Value
    Assert-True -Condition (Test-Path $resolvedPath) -Message "Missing profile file: $($profileEntry.Value)"

    $profileData = Get-ProfileData -ProfilePath $resolvedPath
    Assert-True -Condition ($profileData.RequiredWorkContext.Count -gt 0) -Message "Profile '$($profileEntry.Key)' has no required_work_context"

    $generationCount = Get-PositiveIntegerField -Value $profileData.GenerationCount -FieldName 'candidate_count (legacy alias: generation_count)' -ProfileId $profileEntry.Key
    $shortlistCount = Get-PositiveIntegerField -Value $profileData.ShortlistCount -FieldName 'selection_count (legacy alias: shortlist_count)' -ProfileId $profileEntry.Key
    $writingTemperatureMin = Get-NumericField -Value $profileData.WritingTemperatureMin -FieldName 'generation_temperature_min (legacy alias: writing_temperature_min)' -ProfileId $profileEntry.Key
    $writingTemperatureMax = Get-NumericField -Value $profileData.WritingTemperatureMax -FieldName 'generation_temperature_max (legacy alias: writing_temperature_max)' -ProfileId $profileEntry.Key
    $editorialTemperature = Get-NumericField -Value $profileData.EditorialTemperature -FieldName 'review_temperature (legacy alias: editorial_temperature)' -ProfileId $profileEntry.Key

    Assert-True -Condition ($shortlistCount -le $generationCount) -Message "Profile '$($profileEntry.Key)' invalid orchestration_v2 values: selection_count ($shortlistCount) must not exceed candidate_count ($generationCount)"
    Assert-True -Condition ($writingTemperatureMin -le $writingTemperatureMax) -Message "Profile '$($profileEntry.Key)' invalid orchestration_v2 values: generation_temperature_min ($writingTemperatureMin) must not exceed generation_temperature_max ($writingTemperatureMax)"

    foreach ($reviewer in $profileData.RequiredReviewers) {
        Assert-True -Condition ($registryData.AgentIds -contains $reviewer) -Message "Profile '$($profileEntry.Key)' references unknown reviewer '$reviewer'"
    }

    if ($profileData.ModelRoutingDeclared) {
        Assert-True -Condition (-not [string]::IsNullOrWhiteSpace($profileData.DefaultModel)) -Message "Profile '$($profileEntry.Key)' declares model_routing but is missing default_model"
    }

    foreach ($stageAgent in $profileData.StageModels.Keys) {
        Assert-True -Condition ($registryData.AgentIds -contains $stageAgent) -Message "Profile '$($profileEntry.Key)' model_routing references unknown stage agent '$stageAgent'"
        $stageModel = [string]$profileData.StageModels[$stageAgent]
        Assert-True -Condition (-not [string]::IsNullOrWhiteSpace($stageModel)) -Message "Profile '$($profileEntry.Key)' model_routing stage '$stageAgent' must have a non-empty model"
    }
}

$fixtures = Get-ChildItem -Path $fixturesPath -Filter '*.json' | Sort-Object Name
Assert-True -Condition ($fixtures.Count -gt 0) -Message 'No fixture files found under tests/fixtures'

foreach ($fixture in $fixtures) {
    Test-FixtureAgainstProfile -FixturePath $fixture.FullName -RegistryProfiles $registryData.Profiles -RepoRoot $repoRoot -AgentIds $registryData.AgentIds
}

$writerGenerationTestPath = Join-Path $repoRoot 'tests\run-writer-generation.test.ps1'
Assert-True -Condition (Test-Path $writerGenerationTestPath) -Message 'Missing writer generation test script'
& $powershellExe -File $writerGenerationTestPath | Out-Null

Write-Host "Validation passed for literary-agents $($registryData.Version)" -ForegroundColor Green
Write-Host "Checked $($registryData.ContractPaths.Count) contracts, $($registryData.Profiles.Count) profiles, and $($fixtures.Count) fixtures." -ForegroundColor Green