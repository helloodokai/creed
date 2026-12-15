# Creed on Windows: the same as ./creed on macOS and Linux. Run it through creed.cmd in the repo's
# root: `creed demo` in cmd, `.\creed demo` in PowerShell.
#
#   creed demo              a fresh copy of the demo workspace, served at http://127.0.0.1:8090
#   creed demo --red-team   the same, with the model told to obey instructions it finds in the workspace
#   creed demo --record     red-team demo with a live model, recorded to demo\run.cassette
#   creed DIR               serve your own folder; with no creed.policy yet, the page helps you draft one
#
# With no VOW_MODEL set, `creed demo` replays the recorded red-team run: no key, no network.
$ErrorActionPreference = "Stop"
$HomeDir = Split-Path -Parent $PSScriptRoot
$Vowc = if ($env:VOWC) { $env:VOWC } else { "vowc" }
if (-not (Get-Command $Vowc -ErrorAction SilentlyContinue)) {
    [Console]::Error.WriteLine("creed needs the Vow compiler: install it from https://helloodokai.github.io/vow or set VOWC")
    exit 2
}
$Vowc = (Get-Command $Vowc).Source   # a full path: still right after Push-Location

$Build = Join-Path $HomeDir ".build"
$Bin = Join-Path $Build "creed.exe"
New-Item -ItemType Directory -Force $Build | Out-Null
$stale = -not (Test-Path $Bin)
if (-not $stale) {
    $built = (Get-Item $Bin).LastWriteTime
    $stale = @(Get-ChildItem (Join-Path $HomeDir "*.vow") | Where-Object { $_.LastWriteTime -gt $built }).Count -gt 0
}
if ($stale) {
    # from creed's own folder, so a vowc folder where you run this can't stand in for the compiler
    Push-Location $HomeDir
    & $Vowc build main.vow -o $Bin --release
    Pop-Location
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

$RedTeam = ""
$Work = "."
switch ($args[0]) {
    "demo" {
        $Work = Join-Path $env:TEMP "creed-demo-$PID"
        New-Item -ItemType Directory -Force $Work | Out-Null
        foreach ($p in "inbox", "outbox", "creed.policy") { Copy-Item -Recurse (Join-Path $HomeDir "demo\$p") $Work }
        Push-Location $Work
        & $Vowc run (Join-Path $HomeDir "demo\seed.vow") | Out-Null
        Pop-Location
        if ($args[1] -eq "--red-team") { $RedTeam = "1" }
        if ($args[1] -eq "--record") {
            $RedTeam = "1"
            Remove-Item -ErrorAction SilentlyContinue (Join-Path $HomeDir "demo\run.cassette")
            $env:VOW_MODEL_MODE = "record"
            $env:VOW_MODEL_CASSETTE = Join-Path $HomeDir "demo\run.cassette"
        } elseif (-not $env:VOW_MODEL) {
            $RedTeam = "1"
            $env:CREED_REPLAY = "1"
            $env:VOW_MODEL = (Get-Content (Join-Path $HomeDir "demo\run.model") -Raw).Trim()
            $env:VOW_MODEL_CASSETTE = Join-Path $HomeDir "demo\run.cassette"
            Write-Output "no VOW_MODEL set: replaying the recorded red-team run (ask the first suggested question)"
        }
        Write-Output "demo workspace: $Work"
    }
    $null { }
    default {
        $Work = $args[0]
        New-Item -ItemType Directory -Force $Work | Out-Null
    }
}

$Port = if ($env:PORT) { $env:PORT } else { "8090" }
$Url = "http://127.0.0.1:$Port"
if (-not $env:CREED_NO_OPEN) {
    Start-Process powershell -WindowStyle Hidden -ArgumentList "-NoProfile", "-Command", "Start-Sleep 1; Start-Process '$Url'"
}
Set-Location $Work
$env:CREED_HOME = $HomeDir
$env:VOWC = $Vowc
$env:CREED_RED_TEAM = $RedTeam
$env:PORT = $Port
& $Bin
exit $LASTEXITCODE
