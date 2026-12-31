# The whole test suite, split across several Godot processes.
#   powershell -ExecutionPolicy Bypass -File tests\run_parallel.ps1
# The tests are read from _run() in run_tests.gd, so none can be left out. The
# ones that write to user:// share one process, so they can't trip each other up.
param([int]$Parts = 6, [string]$Godot = "C:\Program Files\Godot\Godot_v4.7.2-stable_win64_console.exe")
$root = Split-Path $PSScriptRoot
$disk = "save_round_trip", "save_format", "packs", "long_career_trim", "discipline", "lineup_gate", "youth_cover_and_knocks", "drop_player", "callups", "rate"
$names = @([IO.File]::ReadAllLines("$PSScriptRoot\run_tests.gd") | ForEach-Object { if ($_ -match '^\ttest_(\w+)\(\)') { $matches[1] } } | Select-Object -Unique)
# The slowest test runs alone; the next slowest are dealt out first, one to a part.
$longest = "full_season_and_split"
$slow = "news", "jobs", "engine_sanity", "home_away_runs", "background", "promoted_rep"
$groups = @(@(, @($names | Where-Object { $disk -contains $_ })) + , @($names | Where-Object { $_ -eq $longest }))
$rest = @($names | Where-Object { $disk -notcontains $_ -and $_ -ne $longest })
$rest = @($rest | Where-Object { $slow -contains $_ }) + @($rest | Where-Object { $slow -notcontains $_ })
for ($k = 0; $k -lt $Parts; $k++) {
	$groups += , @(for ($i = $k; $i -lt $rest.Count; $i += $Parts) { $rest[$i] })
}
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("swof_tests_" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory $tmp | Out-Null
$watch = [Diagnostics.Stopwatch]::StartNew()
$procs = @()
foreach ($g in $groups) {
	$p = Start-Process $Godot -ArgumentList "--headless --path `"$root`" -s tests/run_tests.gd -- --only=$($g -join ',')" -PassThru -WindowStyle Hidden `
		-RedirectStandardOutput "$tmp\$($procs.Count).txt" -RedirectStandardError "$tmp\$($procs.Count).err"
	$null = $p.Handle  # Keeps ExitCode readable once it ends.
	$procs += $p
}
$procs | ForEach-Object { $_.WaitForExit() }
$checks = 0; $fails = 0; $ran = 0; $broken = 0
for ($i = 0; $i -lt $procs.Count; $i++) {
	$summary = $false
	foreach ($l in [IO.File]::ReadAllLines("$tmp\$i.txt")) {
		if ($l -match '^\s+FAIL') { $l }
		elseif ($l -match '^\s+TIME (\S+) (\d+) ms') { $ran++; if ([int]$matches[2] -ge 15000) { "part $i  $($matches[1]) $([int]($matches[2] / 1000))s" } }
		elseif ($l -match '^(\d+) checks, (\d+) failures') { $checks += [int]$matches[1]; $fails += [int]$matches[2]; $summary = $true }
	}
	if (-not $summary -or $procs[$i].ExitCode -ne 0) { $broken++; "part $i exited $($procs[$i].ExitCode), see $tmp\$i.txt" }
}
"$ran of $($names.Count) tests, $checks checks, $fails failures ($([int]$watch.Elapsed.TotalSeconds)s)"
if ($broken -or $fails -or $ran -ne $names.Count) { exit 1 }
Remove-Item -Recurse -Force $tmp
