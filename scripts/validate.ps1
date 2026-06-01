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
    $captureContext = $false
    $captureReviewers = $false

    foreach ($line in $lines) {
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
    }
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

    foreach ($reviewer in $profileData.RequiredReviewers) {
        Assert-True -Condition ($registryData.AgentIds -contains $reviewer) -Message "Profile '$($profileEntry.Key)' references unknown reviewer '$reviewer'"
    }
}

$fixtures = Get-ChildItem -Path $fixturesPath -Filter '*.json' | Sort-Object Name
Assert-True -Condition ($fixtures.Count -gt 0) -Message 'No fixture files found under tests/fixtures'

foreach ($fixture in $fixtures) {
    Test-FixtureAgainstProfile -FixturePath $fixture.FullName -RegistryProfiles $registryData.Profiles -RepoRoot $repoRoot -AgentIds $registryData.AgentIds
}

Write-Host "Validation passed for literary-agents $($registryData.Version)" -ForegroundColor Green
Write-Host "Checked $($registryData.ContractPaths.Count) contracts, $($registryData.Profiles.Count) profiles, and $($fixtures.Count) fixtures." -ForegroundColor Green