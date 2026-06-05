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

$repoRoot = Split-Path -Parent $PSScriptRoot
$scriptPath = Join-Path $repoRoot 'scripts/run-writer-generation.ps1'
$inputPath = Join-Path $repoRoot 'tests/fixtures/essay-sample.json'
$tempBase = Join-Path ([System.IO.Path]::GetTempPath()) ([System.Guid]::NewGuid().ToString('N'))
$firstOutput = Join-Path $tempBase 'first'
$secondOutput = Join-Path $tempBase 'second'
$defaultOutput = Join-Path $tempBase 'default-model'
$fallbackOutput = Join-Path $tempBase 'fallback-model'
$semanticOutput = Join-Path $tempBase 'semantic'
$semanticProfilePath = Join-Path $repoRoot 'semantic-profile.tmp.yaml'
$semanticRegistryPath = Join-Path $repoRoot 'semantic-registry.tmp.yaml'
$semanticInputPath = Join-Path $tempBase 'semantic-input.json'
$fallbackProfilePath = Join-Path $repoRoot 'fallback-profile.tmp.yaml'
$fallbackRegistryPath = Join-Path $repoRoot 'fallback-registry.tmp.yaml'
$fallbackInputPath = Join-Path $tempBase 'fallback-input.json'

$generatedAt = '2026-01-01T00:00:00.0000000Z'
$runId = 'test-run-001'
$model = 'draft-writer-test'
$seed = 'seed-42'
$powershellExe = if (Get-Command pwsh -ErrorAction SilentlyContinue) { 'pwsh' } else { 'powershell' }

try {
    & $powershellExe -File $scriptPath -InputPath $inputPath -OutputDir $firstOutput -GeneratedAt $generatedAt -RunId $runId -Model $model -Seed $seed | Out-Null
    & $powershellExe -File $scriptPath -InputPath $inputPath -OutputDir $secondOutput -GeneratedAt $generatedAt -RunId $runId -Model $model -Seed $seed | Out-Null
    & $powershellExe -File $scriptPath -InputPath $inputPath -OutputDir $defaultOutput -GeneratedAt $generatedAt -RunId 'default-model-run-001' -Seed $seed | Out-Null

    @(
        'profile_id: semantic-test-v1',
        'orchestration_v2:',
        '  candidate_count: 3',
        '  selection_count: 1',
        '  generation_temperature_min: 0.1',
        '  generation_temperature_max: 0.5',
        '  review_temperature: 0.2'
    ) | Set-Content -Path $semanticProfilePath -Encoding UTF8

    @(
        'registry_version: 1.1.0',
        'profiles:',
        '  - id: semantic-test-v1',
        '    config: semantic-profile.tmp.yaml'
    ) | Set-Content -Path $semanticRegistryPath -Encoding UTF8

    @(
        '{',
        '  "profile_id": "semantic-test-v1",',
        '  "work_id": "semantic-work",',
        '  "central_task": "Verify semantic orchestration aliases"',
        '}'
    ) | Set-Content -Path $semanticInputPath -Encoding UTF8

    @(
        'profile_id: fallback-test-v1',
        'orchestration_v2:',
        '  generation_count: 2',
        '  shortlist_count: 1',
        '  writing_temperature_min: 0.2',
        '  writing_temperature_max: 0.4',
        '  editorial_temperature: 0.2'
    ) | Set-Content -Path $fallbackProfilePath -Encoding UTF8

    @(
        'registry_version: 1.1.0',
        'profiles:',
        '  - id: fallback-test-v1',
        '    config: fallback-profile.tmp.yaml'
    ) | Set-Content -Path $fallbackRegistryPath -Encoding UTF8

    @(
        '{',
        '  "profile_id": "fallback-test-v1",',
        '  "work_id": "fallback-work",',
        '  "central_task": "Verify default fallback without model_routing"',
        '}'
    ) | Set-Content -Path $fallbackInputPath -Encoding UTF8

    & $powershellExe -File $scriptPath -InputPath $semanticInputPath -OutputDir $semanticOutput -RegistryPath $semanticRegistryPath -GeneratedAt $generatedAt -RunId 'semantic-run-001' -Model $model -Seed $seed | Out-Null
    & $powershellExe -File $scriptPath -InputPath $fallbackInputPath -OutputDir $fallbackOutput -RegistryPath $fallbackRegistryPath -GeneratedAt $generatedAt -RunId 'fallback-run-001' -Seed $seed | Out-Null

    $firstFiles = @(Get-ChildItem -Path $firstOutput -Filter 'variant-*.json' | Sort-Object Name)
    $secondFiles = @(Get-ChildItem -Path $secondOutput -Filter 'variant-*.json' | Sort-Object Name)

    Assert-True -Condition ($firstFiles.Count -eq 4) -Message "Expected 4 artifacts, got $($firstFiles.Count)"
    Assert-True -Condition ($secondFiles.Count -eq 4) -Message "Expected 4 artifacts, got $($secondFiles.Count)"
    $defaultFiles = @(Get-ChildItem -Path $defaultOutput -Filter 'variant-*.json' | Sort-Object Name)
    Assert-True -Condition ($defaultFiles.Count -eq 4) -Message "Expected 4 default-model artifacts, got $($defaultFiles.Count)"
    $semanticFiles = @(Get-ChildItem -Path $semanticOutput -Filter 'variant-*.json' | Sort-Object Name)
    Assert-True -Condition ($semanticFiles.Count -eq 3) -Message "Expected 3 semantic artifacts, got $($semanticFiles.Count)"
    $fallbackFiles = @(Get-ChildItem -Path $fallbackOutput -Filter 'variant-*.json' | Sort-Object Name)
    Assert-True -Condition ($fallbackFiles.Count -eq 2) -Message "Expected 2 fallback artifacts, got $($fallbackFiles.Count)"

    $expectedTemps = @(0.7, 0.8, 0.9, 1.0)
    for ($i = 0; $i -lt $firstFiles.Count; $i++) {
        $firstVariant = Get-Content -Raw -Path $firstFiles[$i].FullName | ConvertFrom-Json
        $secondVariant = Get-Content -Raw -Path $secondFiles[$i].FullName | ConvertFrom-Json

        Assert-True -Condition ($firstVariant.run_id -eq $runId) -Message "variant $i missing run_id"
        Assert-True -Condition ($firstVariant.variant_id -eq "test-run-001-variant-$('{0:d2}' -f ($i + 1))") -Message "variant $i has unexpected variant_id"
        Assert-True -Condition ([math]::Abs([double]$firstVariant.writing_temperature - $expectedTemps[$i]) -lt 0.000001) -Message "variant $i temperature mismatch"
        Assert-True -Condition ($firstVariant.metadata.timestamp -eq $generatedAt) -Message "variant $i missing timestamp metadata"
        Assert-True -Condition ($firstVariant.metadata.model -eq $model) -Message "variant $i missing model metadata"

        Assert-True -Condition ($firstVariant.writing_temperature -eq $secondVariant.writing_temperature) -Message "temperature sweep is not deterministic for variant $i"
    }

    $semanticExpectedTemps = @(0.1, 0.3, 0.5)
    for ($i = 0; $i -lt $semanticFiles.Count; $i++) {
        $semanticVariant = Get-Content -Raw -Path $semanticFiles[$i].FullName | ConvertFrom-Json
        Assert-True -Condition ([math]::Abs([double]$semanticVariant.writing_temperature - $semanticExpectedTemps[$i]) -lt 0.000001) -Message "semantic variant $i temperature mismatch"
    }

    $defaultVariant = Get-Content -Raw -Path $defaultFiles[0].FullName | ConvertFrom-Json
    Assert-True -Condition ($defaultVariant.metadata.model -eq 'GPT-4.1 mini') -Message 'Expected profile default model GPT-4.1 mini when -Model is omitted'

    $fallbackVariant = Get-Content -Raw -Path $fallbackFiles[0].FullName | ConvertFrom-Json
    Assert-True -Condition ($fallbackVariant.metadata.model -eq 'GPT-4.1 mini') -Message 'Expected global fallback model GPT-4.1 mini when model_routing is missing'

    Write-Host 'run-writer-generation.test.ps1 passed' -ForegroundColor Green
}
finally {
    if (Test-Path $tempBase) {
        Remove-Item -Path $tempBase -Recurse -Force
    }
    if (Test-Path $semanticProfilePath) {
        Remove-Item -Path $semanticProfilePath -Force
    }
    if (Test-Path $semanticRegistryPath) {
        Remove-Item -Path $semanticRegistryPath -Force
    }
    if (Test-Path $fallbackProfilePath) {
        Remove-Item -Path $fallbackProfilePath -Force
    }
    if (Test-Path $fallbackRegistryPath) {
        Remove-Item -Path $fallbackRegistryPath -Force
    }
}
