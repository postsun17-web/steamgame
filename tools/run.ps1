# Developer helper: runs Godot from the command line for this project.
#   tools\run.ps1 import            register new scripts / import new PNG, WAV files
#   tools\run.ps1 gen [filter]      regenerate procedural sprites (then imports them)
#   tools\run.ps1 test              headless unit tests
#   tools\run.ps1 verify            all headless tests, including all 38 missions
#   tools\run.ps1 launch            open the game in its own window
#   tools\run.ps1 probe [months]    print how the untouched starting village fares month by month
#   tools\run.ps1 shots <scenario>  run an autoplay scenario and save screenshots to .shots\
#                                   scenarios: voices, households, expressions, folios, fit, windows, safeguards, homes, muster, streets, nations, letters, title, village, build, ui, city, stages, campaign, battle, affairs, input, journal, locales, all
#   tools\run.ps1 play              start the game
#   tools\run.ps1 edit              open the project in the Godot editor
param(
    [Parameter(Position = 0)][string]$Mode = "play",
    [Parameter(Position = 1)][string]$Arg = ""
)

$root = Split-Path -Parent $PSScriptRoot
$pkg = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"
$godot = Get-ChildItem $pkg -Recurse -Filter "Godot_v*_win64_console.exe" -ErrorAction SilentlyContinue |
    Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty FullName
if (-not $godot) {
    $cmd = Get-Command godot -ErrorAction SilentlyContinue
    if ($cmd) { $godot = $cmd.Source }
}
if (-not $godot) { Write-Error "Godot executable not found."; exit 1 }

switch ($Mode) {
    "launch" {
        if (-not (Test-Path (Join-Path $root ".godot/global_script_class_cache.cfg"))) {
            & $godot --headless --path $root --import
            if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
        }
        $gui = $godot -replace '_console\.exe$', '.exe'
        if (-not (Test-Path -LiteralPath $gui)) { $gui = $godot }
        Start-Process -FilePath $gui -WorkingDirectory $root -ArgumentList '--path', '.' -ErrorAction Stop
        exit 0
    }
    "import" { & $godot --headless --path $root --import }
    "gen" {
        & $godot --headless --path $root -s res://tools/spritegen/main.gd -- $Arg
        if ($LASTEXITCODE -eq 0) { & $godot --headless --path $root --import | Out-Null }
    }
    "test" { & $godot --headless --path $root -s res://tests/run_tests.gd -- $Arg }
    "verify" {
        foreach ($suite in "run_tests", "local_voice_test", "house_life_test", "mission_paths_test", "civic_growth_test", "household_test", "economy_flow_test", "business_closure_test", "living_cities_test", "treasury_test", "fiscal_stability_test", "local_labor_test", "relief_test", "relief_routes_test", "tang_neighborhood_test", "festival_night_test", "portrait_test", "expression_test", "letter_mood_test", "street_art_test", "muster_art_test", "era_art_test", "voyage_test", "audio_test", "civic_test", "legacy_test", "district_test", "street_life_test", "campaign_depth_test", "district_play", "campaign_play") {
            & $godot --headless --path $root -s "res://tests/$suite.gd"
            if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
        }
    }
    "probe" { & $godot --headless --path $root -s res://tests/probe.gd -- $Arg }
    "shots" {
        $out = Join-Path $root ".shots"
        New-Item -ItemType Directory -Force $out | Out-Null
        # --quit-after is a safety net so a broken script can never leave the window hanging.
        & $godot --path $root --resolution 1600x900 --position 40,40 --quit-after 9000 -- "--autoplay=$Arg" "--shots=$out"
    }
    "audio" { & $godot --headless --path $root -s res://tools/audiogen/main.gd -- $Arg }
    "audiotest" { & $godot --headless --path $root -s res://tests/audio_test.gd -- $Arg }
    "check" { & $godot --headless --path $root -s res://tools/audiocheck.gd -- $Arg }
    "play" { & $godot --path $root }
    "edit" { & $godot --path $root -e }
    default { Write-Error "Unknown mode '$Mode'"; exit 1 }
}
exit $LASTEXITCODE
