# Milestone A exit-gate suite runner
param()
$ErrorActionPreference = "Continue"
$godot = "C:\Users\tr\Documents\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe"
$root = "C:\Users\tr\Documents\project colonylife"
$tests = @(
  "autonomy_test","build_flow_test","day_night_test","economy_test","elevation_test",
  "food_autonomy_test","hud_integration_test","input_cancel_test","job_system_test",
  "main_menu_test","migration_test","milestone1_test","name_and_bar_test",
  "needs_behavior_test","night_work_test","path_transition_test","raid_test",
  "resource_db_test","save_identity_test","save_load_test","scene_smoke",
  "smooth_path_test","ui_setup_test","ux_feedback_test","visual_pick_test","world_gen_test"
)
$results = @()
foreach ($t in $tests) {
  $job = Start-Job -ScriptBlock {
    param($g, $r, $name)
    $out = & $g --headless --path $r --script "res://tests/$name.gd" 2>&1 | Out-String
    [PSCustomObject]@{ Test = $name; ExitCode = $LASTEXITCODE; Output = $out }
  } -ArgumentList $godot, $root, $t
  if (Wait-Job $job -Timeout 120) {
    $res = Receive-Job $job
    $pass = ($res.ExitCode -eq 0) -and ($res.Output -notmatch "SCRIPT ERROR") -and ($res.Output -notmatch "Assertion failed")
    $results += [PSCustomObject]@{ Test = $t; Pass = $pass }
    Write-Host ("{0} : {1}" -f $t, $(if ($pass) {"PASS"} else {"FAIL"}))
  } else {
    Stop-Job $job
    $results += [PSCustomObject]@{ Test = $t; Pass = $false }
    Write-Host "$t : TIMEOUT"
  }
  Remove-Job $job -Force
}
$results | ConvertTo-Json | Set-Content -Encoding UTF8 "$root\.planning\milestone-a-stabilize\exit_gate_results.json"
$failures = $results | Where-Object { -not $_.Pass }
Write-Host ""
Write-Host ("TOTAL: {0}/{1} PASS" -f ($results.Count - $failures.Count), $results.Count)
if ($failures) { Write-Host "FAILURES:"; $failures | ForEach-Object { Write-Host " - $($_.Test)" } }
