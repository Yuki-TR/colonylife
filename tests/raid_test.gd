extends SceneTree

# Faz 6 kabul: akin + kac/savas + olum modeli.

func _wait(cond: Callable, max_frames: int) -> bool:
	var i := 0
	while i < max_frames:
		if cond.call():
			return true
		await physics_frame
		i += 1
	return cond.call()

func _init() -> void:
	print("=== Akin testi ===")
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame

	var world = game.world

	# --- 1) raid baslat ---
	game._start_raid()
	assert(game.raid_active, "raid aktif")
	assert(game.raiders.size() >= 1, "dusman dogdu")

	# --- 2) kacanlar: korkak kolonist uzaklasmali ---
	for c in game.colonists:
		c.brave = false
	var r0: Raider = game.raiders[0]
	var kurban: Colonist = game.colonists[1]
	r0.global_position = world.cell_to_world(kurban.get_cell_approx())
	r0._target = kurban
	var kacti := await _wait(func() -> bool:
		return kurban.state == Colonist.State.MOVING or kurban.fleeing_until > 0.0, 600)
	assert(kacti, "korkak kolonist KACMALI (FLEEING/MOVING)")
	print("[OK] kacan davranisi")

	# --- 3) savanan: cesur kolonist vuruyor mu ---
	var cesur: Colonist = game.colonists[0]
	cesur.brave = true
	cesur.fleeing_until = 0.0
	cesur.cancel_current_job()
	var r1: Raider = null
	if game.raiders.size() > 1:
		r1 = game.raiders[1]
	else:
		r1 = Raider.new()
		r1.game_time_scale_getter = func(): return 1.0
		r1.setup(world, base_free_cell(game))
		game.add_child(r1)
		r1.died.connect(game._on_raider_died)
		game.raiders.append(r1)
		game.raid_active = true
	var hp_before := r1.hp
	r1.global_position = world.cell_to_world(cesur.get_cell_approx()) + Vector2(20, 0)
	r1._target = cesur
	var vurdu := await _wait(func() -> bool:
		return is_instance_valid(r1) == false or r1.hp < hp_before or cesur.hp < Colonist.HP_MAX, 700)
	assert(vurdu, "cesur kolonist savasmali (dusman hasar almali)")
	print("[OK] savanan davranisi: dusman hasari / karşilikli combat")

	# --- 4) olum modeli: kolonist olunce listeden + bardan cikmali ---
	var once_sayi: int = game.colonists.size()
	var kurban2: Colonist = game.colonists[game.colonists.size() - 1]
	kurban2.take_damage(1000.0)
	assert(kurban2.is_dead(), "olum durumu")
	assert(not (game.colonists as Array).has(kurban2), "kolonist listeden cikmali")
	assert(game.bar.colonist_buttons.size() == once_sayi - 1, "bar portresi de dustu")
	print("[OK] olum modeli: liste + bar temizligi")

	# --- 5) tum dusmanler olunca raid biter ---
	for r in game.raiders.duplicate():
		if is_instance_valid(r):
			r.take_damage(999.0)
	var bitti := await _wait(func() -> bool: return not game.raid_active, 300)
	assert(bitti, "tum dusmanler olu -> raid bitmeli")
	print("[OK] raid sonlanma")

	print("=== TUM AKIN TESTLERI GECTI ===")
	quit()


func base_free_cell(game: Node) -> Vector2i:
	var b: Vector2i = game._last_spawn_cell
	for off in [Vector2i(3, 0), Vector2i(0, 3), Vector2i(-3, 1), Vector2i(1, -3)]:
		var cand: Vector2i = b + off
		if game.world.is_walkable(cand):
			return cand
	return b
