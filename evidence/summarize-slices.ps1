$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    $rows = foreach ($pair in @('AC','BD','AB','CD')) {
        $plate = (Get-Content -Raw "$pair.result.json" | ConvertFrom-Json).sliced_plates[0]
        $gcode = tar -xOf "$pair.sliced.3mf" Metadata/plate_1.gcode
        if ($LASTEXITCODE -ne 0) { throw "Unable to read $pair G-code" }
        $printing = $false
        $tools = @(foreach ($line in $gcode) {
            if ($line -match '^; CHANGE_LAYER') { $printing = $true }
            if (!$printing -and $line -match '^;VT([01]) H') { $Matches[1] }
            if ($printing -and $line -match '^T([01])(?:\s|$)') { $Matches[1] }
        })
        if ($tools.Count -lt 2) { throw "Missing expected color transitions for $pair" }
        $changes = 0
        for ($i = 1; $i -lt $tools.Count; $i++) {
            if ($tools[$i] -ne $tools[$i-1]) { $changes++ }
        }
        [pscustomobject]@{
            Pair = $pair
            LayerCount = @($gcode | Where-Object { $_ -match '^; CHANGE_LAYER' }).Count
            ModelGrams = ($plate.filaments | Measure-Object main_used_g -Sum).Sum
            TotalGrams = ($plate.filaments | Measure-Object total_used_g -Sum).Sum
            EstimatedSeconds = $plate.total_predication
            GCodeChanges = $changes
            ReportedChanges = $plate.filament_change_times
            ToolSequence = $tools -join '>'
            ReportedSlots = $plate.filaments.id -join ','
            Warning = $plate.warning_message
        }
    }
    $rows | Format-Table -AutoSize
    $rows | Export-Csv -LiteralPath 'summary.csv'
} finally { Pop-Location }

