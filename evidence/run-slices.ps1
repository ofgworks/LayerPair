$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
$isolatedNames = @('APPDATA','LOCALAPPDATA','TEMP','TMP')
$originalEnvironment = @{}
try {
    foreach ($name in $isolatedNames) {
        $originalEnvironment[$name] = [Environment]::GetEnvironmentVariable($name)
        [Environment]::SetEnvironmentVariable($name, $PSScriptRoot)
    }
    & "$PSScriptRoot/make-inputs.ps1"
    foreach ($pair in @('AC','BD','AB','CD')) {
        $exe = 'C:/Program Files/Bambu Studio/bambu-studio.exe'
        $argsText = "--slice 1 --arrange 0 --debug 3 --export-3mf $pair.sliced.3mf $pair.3mf"
        $proc = Start-Process -FilePath $exe -ArgumentList $argsText -WindowStyle Hidden -RedirectStandardOutput "$pair.stdout.txt" -RedirectStandardError "$pair.stderr.txt" -PassThru
        if (!$proc.WaitForExit(25000)) { $proc.Kill(); throw "$pair slicing timed out" }
        Copy-Item -LiteralPath 'result.json' -Destination "$pair.result.json" -Force
        $report = Get-Content -Raw "$pair.result.json" | ConvertFrom-Json
        if ($proc.ExitCode -ne 0 -or $report.return_code -ne 0 -or !$report.sliced_plates -or !(Test-Path "$pair.sliced.3mf")) {
            throw "$pair failed. Process exit code $($proc.ExitCode). $($report.error_string)"
        }
    }
} finally {
    foreach ($name in $isolatedNames) { [Environment]::SetEnvironmentVariable($name, $originalEnvironment[$name]) }
    Pop-Location
}
