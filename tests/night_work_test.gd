extends SceneTree

# TD-27 / Milestone A05 kabul testi: gece çarpanı ayrımı
#
# Garanti eder:
#  1) Gece work_speed_modifier < 1 olur; need/move modifier'ları 1 KALIR.
#  2) Davranışsal: aynı iş gecede yavaş, gündüz tam hızda ilerler (~0.7x).
#  3) İhtiyaç azalması gece-gündüz AYNI hızda akar (artık gece yavaşlamaz).

const NOON_TIME := 0.50
const NIGHT_TIME := 0.95
const FRAMES := 90   # X1'de ~1.5 oyun-saniyesi

func _ensure_idle(c: Colonist, max_frames: int = 600) -> void:
	var i := 0
	while c.state != Colonist.State.IDLE and i < max_frames:
		await physics_frame
		i += 1


## Kolonisti sahte bir işle WORKING'e alir, FRAMES boyunca zorlanmis gun saatiyle
## kosar; is ilerlemesi ve aclik azalmasini dondurur.
func _run_work_probe(game: Node, is_night: bool) -> Dictionary:
	var c0: Colonist = game.colonists[0]
	await _ensure_idle(c0)
	c0.cancel_current_job()
	var probe_job := Job.new(Job.Type.MOVE, Vector2i(1, 1))
	probe_job.work_duration = 999.0
	probe_job.assign(c0)
	probe_job.start_work()   # tick_work yalnizca IN_PROGRESS'te ilerler
	c0.current_job = probe_job
	c0.start_working()
	assert(c0.state == Colonist.State.WORKING, "probe kolonist WORKING olmali")

	var hunger_before: float = c0.needs.hunger
	for i in range(FRAMES):
		game.day_time = NIGHT_TIME if is_night else NOON_TIME
		await physics_frame

	var out := {
		"work": float(probe_job.work_elapsed),
		"hunger_drop": hunger_before - float(c0.needs.hunger),
	}
	c0.cancel_current_job()
	return out


func _init() -> void:
	print("=== Gece çarpanı ayrımı testi (TD-27) ===")
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame
	game.time_manager.set_speed(TimeManager.Speed.X1)

	# --- 1) bayraklar: gece yalnızca iş modifiyeli ---
	game.day_time = NIGHT_TIME
	await physics_frame
	var lf: float = game._light_factor()
	assert(lf < 1.0, "gece ışık faktörü < 1")
	for c in game.colonists:
		assert(is_equal_approx(c.work_speed_modifier, lf),
			"gece work_speed_modifier ışığa eşit (%f)" % c.work_speed_modifier)
		assert(is_equal_approx(c.need_rate_modifier, 1.0), "gece ihtiyaç hızı 1.0")
		assert(is_equal_approx(c.move_speed_modifier, 1.0), "gece hareket hızı 1.0")
		assert(c.simulation_delta > 0.0, "simülasyon akıyor (pause değil)")
	print("[OK] gece bayrakları: work=%.2f, need=1, move=1" % lf)

	# --- 2+3) davranışsal ölçüm ---
	var day := await _run_work_probe(game, false)
	var night := await _run_work_probe(game, true)

	var ratio: float = float(night["work"]) / max(float(day["work"]), 0.0001)
	assert(ratio < 0.95,
		"gece işi YAVAŞLATMALI: gece/gündüz oranı %.2f" % ratio)
	assert(ratio > 0.4,
		"gece işi durdurmamalı (0.7 beklenir): %.2f" % ratio)
	# gündüz iş hızı tam: FRAMES frame * (1/60) s ≈ work_elapsed
	var expected := float(FRAMES) / 60.0
	assert(abs(float(day["work"]) - expected) < 0.25,
		"gündüz iş hızı 1.0'a yakın (%.2f ≈ %.2f)" % [float(day["work"]), expected])
	print("[OK] iş ilerlemesi: gündüz %.2fs, gece %.2fs (oran %.2f)" % [
		float(day["work"]), float(night["work"]), ratio])

	assert(float(day["hunger_drop"]) > 0.0, "gündüz açlık düşüyor")
	var hd_ratio: float = float(night["hunger_drop"]) / max(float(day["hunger_drop"]), 0.0001)
	assert(hd_ratio > 0.9 and hd_ratio < 1.1,
		"açlık azalması gece=gündüz (%.2f)" % hd_ratio)
	print("[OK] ihtiyaç hızı gece değişmiyor (oran %.2f)" % hd_ratio)

	print("=== GECE ÇARPANI TESTLERI GECTI ===")
	quit()
