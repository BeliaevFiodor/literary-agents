param(
    [string]$InputPath,
    [string]$ReviewMode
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

function Normalize-Line {
    param([string]$Line)

    $s = $Line.ToLowerInvariant().Trim()
    $s = [regex]::Replace($s, '[^\p{L}\p{N}\s-]', '')
    $s = [regex]::Replace($s, '\s+', ' ')
    return $s
}

function Get-TextBody {
    param([string]$RawText)

    if ($RawText -match '(?s)##\s+Draft Text\s*(.+)$') {
        return $Matches[1].Trim()
    }

    return $RawText.Trim()
}

function Get-Metrics {
    param([string]$Body)

    $lines = $Body -split "`r?`n"
    $nonEmptyLines = @($lines | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    $paragraphs = @([regex]::Split($Body.Trim(), "(\r?\n){2,}") | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    $words = [regex]::Matches($Body, '\p{L}+[\p{L}\p{M}\p{N}-]*')

    $avgWordsPerLine = 0.0
    if ($nonEmptyLines.Count -gt 0) {
        $lineWordCounts = foreach ($l in $nonEmptyLines) {
            ([regex]::Matches($l, '\p{L}+[\p{L}\p{M}\p{N}-]*')).Count
        }

        if ($lineWordCounts.Count -gt 0) {
            $avgWordsPerLine = ($lineWordCounts | Measure-Object -Average).Average
        }
    }

    $dialogLines = @($nonEmptyLines | Where-Object { $_ -match '^\s*[—-]\s+' }).Count
    $questionCount = ([regex]::Matches($Body, '\?')).Count
    $listLineCount = @($nonEmptyLines | Where-Object { $_ -match '^\s*[-*]\s+' }).Count
    $shortLineCount = @($nonEmptyLines | Where-Object {
        ([regex]::Matches($_, '\p{L}+[\p{L}\p{M}\p{N}-]*')).Count -le 6
    }).Count

    $normalized = @($nonEmptyLines | ForEach-Object { Normalize-Line $_ } | Where-Object { $_.Length -ge 10 })
    $refrainLine = ''
    $refrainCount = 0
    if ($normalized.Count -gt 0) {
        $group = $normalized | Group-Object | Sort-Object Count -Descending | Select-Object -First 1
        if ($null -ne $group -and $group.Count -ge 2) {
            $refrainLine = $group.Name
            $refrainCount = $group.Count
        }
    }

    return [pscustomobject]@{
        NonEmptyLineCount = $nonEmptyLines.Count
        ParagraphCount = $paragraphs.Count
        WordCount = $words.Count
        AvgWordsPerLine = [math]::Round($avgWordsPerLine, 2)
        DialogLines = $dialogLines
        QuestionCount = $questionCount
        ListLineCount = $listLineCount
        ShortLineCount = $shortLineCount
        RefrainLine = $refrainLine
        RefrainCount = $refrainCount
    }
}

function Build-PoetryReport {
    param(
        [string]$InputPath,
        [pscustomobject]$M
    )

    $findings = @()

    if ($M.ParagraphCount -ge 10 -and $M.AvgWordsPerLine -ge 11) {
        $findings += '- high: Text stays prose-dominant (long paragraph flow and high line density), so poem shape is not yet legible.'
    }

    if ($M.RefrainCount -lt 2) {
        $findings += '- medium: No stable recurring line anchor found; image system may feel fragmentary instead of cumulative.'
    }

    if ($M.ShortLineCount -lt [math]::Max(4, [math]::Floor($M.NonEmptyLineCount * 0.2))) {
        $findings += '- medium: Line-level cadence has too few short pressure lines, which weakens breath contrast for poetry mode.'
    }

    if ($M.QuestionCount -ge 4) {
        $findings += '- low: Several questions detected; check that they are not rhetorical fillers.'
    }

    if ($findings.Count -eq 0) {
        $findings += '- low: No critical structural poetry blockers detected by heuristics.'
    }

    $verdict = 'pass_with_notes'
    if ($findings -match 'high:') {
        $verdict = 'revise_poem'
    }

    $report = @"
# Literary Review Report

- mode: poetry
- source: $InputPath
- verdict: $verdict

## Metrics
- non_empty_lines: $($M.NonEmptyLineCount)
- paragraphs: $($M.ParagraphCount)
- words: $($M.WordCount)
- avg_words_per_line: $($M.AvgWordsPerLine)
- detected_refrain_count: $($M.RefrainCount)

## Findings
$(($findings -join "`n"))

## Keep
- Preserve the strongest sensory nodes and pressure moments.
- Keep contrast between physical action and internal interpretation.

## Revise
- Compress explanatory prose and promote image-driven progression.
- Build a clearer stanza rhythm with controlled breath shifts.

## Next Pass
- Draft 5-7 stanzas where each stanza carries one pressure step: approach, edge, rupture, hold, crossing, status shift.
"@

    return $report.Trim()
}

function Build-SongReport {
    param(
        [string]$InputPath,
        [pscustomobject]$M,
        [string]$Body
    )

    $findings = @()
    # Keep this ASCII-only to avoid encoding-dependent parser issues in PowerShell hosts.
    $hasSectionLabels = $Body -match '(?im)^\s*(verse|chorus|bridge)\b'

    if ($M.RefrainCount -lt 2) {
        $findings += '- high: No repeatable hook/refrain detected; song mode needs a line that returns.'
    }

    if (-not $hasSectionLabels) {
        $findings += '- medium: No explicit verse/chorus structure markers found.'
    }

    if ($M.AvgWordsPerLine -ge 10) {
        $findings += '- high: Average line density is high for singable phrasing; lines likely need compression.'
    }

    if ($M.ParagraphCount -ge 9) {
        $findings += '- medium: Block architecture is prose-like; reframe into verse/chorus blocks.'
    }

    if ($M.ShortLineCount -lt [math]::Max(4, [math]::Floor($M.NonEmptyLineCount * 0.25))) {
        $findings += '- medium: Too few short impact lines for rhythmic lift and chorus landing.'
    }

    if ($findings.Count -eq 0) {
        $findings += '- low: No critical song-structure blockers detected by heuristics.'
    }

    $verdict = 'pass_with_notes'
    if ($findings -match 'high:') {
        $verdict = 'revise_song'
    }

    $report = @"
# Literary Review Report

- mode: song
- source: $InputPath
- verdict: $verdict

## Metrics
- non_empty_lines: $($M.NonEmptyLineCount)
- paragraphs: $($M.ParagraphCount)
- words: $($M.WordCount)
- avg_words_per_line: $($M.AvgWordsPerLine)
- detected_refrain_count: $($M.RefrainCount)

## Findings
$(($findings -join "`n"))

## Keep
- Keep the central tension and strongest physical images.
- Preserve one core statement that can become a chorus hook.

## Revise
- Rebuild into verse/chorus form with recurring hook.
- Shorten lines for singability and rhythmic clarity.

## Next Pass
- Target shape: Verse 1 (8 lines) -> Pre-chorus (2-4 lines) -> Chorus (4 lines, repeatable) -> Verse 2 -> Bridge -> Final Chorus.
"@

    return $report.Trim()
}

Assert-True -Condition (-not [string]::IsNullOrWhiteSpace($InputPath)) -Message 'InputPath is required.'
if ([string]::IsNullOrWhiteSpace($ReviewMode)) {
    $ReviewMode = 'poetry'
}
Assert-True -Condition (@('poetry', 'song') -contains $ReviewMode) -Message "ReviewMode must be one of: poetry, song"

$resolvedInput = Resolve-Path -Path $InputPath -ErrorAction Stop
$raw = Get-Content -Raw -Path $resolvedInput
$body = Get-TextBody -RawText $raw

Assert-True -Condition (-not [string]::IsNullOrWhiteSpace($body)) -Message 'Input text body is empty.'

$metrics = Get-Metrics -Body $body

switch ($ReviewMode) {
    'poetry' {
        Build-PoetryReport -InputPath $resolvedInput -M $metrics | Write-Output
    }
    'song' {
        Build-SongReport -InputPath $resolvedInput -M $metrics -Body $body | Write-Output
    }
}
