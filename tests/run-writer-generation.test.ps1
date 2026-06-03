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

$generatedAt = '2026-01-01T00:00:00.0000000Z'
$runId = 'test-run-001'
$model = 'draft-writer-test'
$seed = 'seed-42'

try {
    pwsh -File $scriptPath -InputPath $inputPath -OutputDir $firstOutput -GeneratedAt $generatedAt -RunId $runId -Model $model -Seed $seed | Out-Null
    pwsh -File $scriptPath -InputPath $inputPath -OutputDir $secondOutput -GeneratedAt $generatedAt -RunId $runId -Model $model -Seed $seed | Out-Null

    $firstFiles = @(Get-ChildItem -Path $firstOutput -Filter 'variant-*.json' | Sort-Object Name)
    $secondFiles = @(Get-ChildItem -Path $secondOutput -Filter 'variant-*.json' | Sort-Object Name)

    Assert-True -Condition ($firstFiles.Count -eq 4) -Message "Expected 4 artifacts, got $($firstFiles.Count)"
    Assert-True -Condition ($secondFiles.Count -eq 4) -Message "Expected 4 artifacts, got $($secondFiles.Count)"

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

    Write-Host 'run-writer-generation.test.ps1 passed' -ForegroundColor Green
}
finally {
    if (Test-Path $tempBase) {
        Remove-Item -Path $tempBase -Recurse -Force
    }
}
