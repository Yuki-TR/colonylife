# Headless test suite runner (sekansel — Start-Job timeout artefakti uretmez)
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
$fails = @()
foreach ($t in $tests) {
  & $godot --headless --path $root --script "res://tests/$t.gd" > "$env:TEMP\cl_test.out" 2>&1
  if ($LASTEXITCODE -eq 0) { Write-Host "$t PASS" }
  else { Write-Host "$t FAIL exit=$LASTEXITCODE"; $fails += $t }
}
Write-Host ""
Write-Host ("TOTAL: {0}/{1} PASS" -f ($tests.Count - $fails.Count), $tests.Count)
if ($fails) { Write-Host "FAILURES:"; $fails | ForEach-Object { Write-Host " - $_" }; exit 1 }
