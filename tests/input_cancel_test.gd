extends SceneTree

# TD-20 giris yolu testi (transform-bagimsiz):
# 1) insa tasari -> Iptal modunda ayni hucre -> isaret+is kalkmali
# 2) kesim tasari -> alan iptali -> kalkmali
# 3) hayalet X (agaci kesilmis) -> iptal/temizlik
# 4) TD-14: tus basili degilken hareket surukleme baslatmaz (sentetik event)

var game: Node

func _press(pos: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = pos
	game._unhandled_input(ev)

func _release(pos: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = false
	ev.position = pos
	game._unhandled_input(ev)

func _motion(to: Vector2, held: bool) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = to
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	game._unhandled_input(ev)

func _init() -> void:
	print("=== Giris yolu (iptal) testi ===")
	game = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame

	var world = game.world
	var stockpile = game.stockpile
	var base: Vector2i = game._last_spawn_cell
	var bcell := Vector2i(-1, -1)
	for off in [Vector2i(0, -2), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2)]:
		if world.is_walkable(base + off):
			bcell = base + off
			break
	assert(bcell.x >= 0, "insa hucresi bulunamadi")

	# --- 1) INSA TASARLA -> IPTAL ---
	stockpile.deposit(&"wood", 10)
	game._set_input_mode(2)   # DESIGNATE_BUILD
	game.selected_building_id = &"wall"
	game._handle_click(world.cell_to_world(bcell))
	assert((game.build_designation_cells as Array).has(bcell), "insa isareti konmali")
	assert(game.job_manager.find_build_at(bcell) != null, "insa isi acilmali")

	game._set_input_mode(3)   # CANCEL
	game._handle_click(world.cell_to_world(bcell))   # Iptal modunda tiklama
	assert(not (game.build_designation_cells as Array).has(bcell), "insa isareti kalkmali")
	assert(game.job_manager.find_build_at(bcell) == null, "insa isi iptal olmali")
	print("[OK] yapi: tasarlandi -> Iptal moduyla tamamen kaldirildi")

	# --- 2) KESIM TASARLA -> ALAN IPTALI ---
	game._set_input_mode(1)   # DESIGNATE_HARVEST
	var trees: Array = []
	for o in game.world_objects:
		if o.object_type == WorldObject.ObjectType.TREE:
			trees.append(o)
	assert(trees.size() >= 2, "iki agac olmali")
	# SADECE ilk iki agaci isaretle (digerleri karismasin)
	var t0: WorldObject = trees[0]
	var t1: WorldObject = trees[1]
	game.designated_harvest_cells.append(t0.cell)
	game.designated_harvest_cells.append(t1.cell)
	game._confirm_harvest_designations()
	var marked: int = game.designated_harvest_cells.size()
	assert(marked >= 2, "kesim isaretleri kondu")

	game._set_input_mode(3)
	# DIKKAT: +/-40px merkezden otelemek kenar karelerde disari tasabilir
	# (floor sinifi). Deterministik yol: hucre uzayinda genisletilmis kutunun
	# MERKEZLERinden gecen rect.
	var minc := Vector2i(mini(t0.cell.x, t1.cell.x), mini(t0.cell.y, t1.cell.y)) - Vector2i(1, 1)
	var maxc := Vector2i(maxi(t0.cell.x, t1.cell.x), maxi(t0.cell.y, t1.cell.y)) + Vector2i(1, 1)
	game._apply_rect_selection(world.cell_to_world(minc), world.cell_to_world(maxc))
	assert(game.designated_harvest_cells.size() == marked - 2 or game.designated_harvest_cells.size() == 0,
		"alan iptali isaretli ikiliyi silmeli")
	assert(not (game.designated_harvest_cells as Array).has(t0.cell), "t0 X kalkmali")
	assert(not (game.designated_harvest_cells as Array).has(t1.cell), "t1 X kalkmali")
	print("[OK] kesim: alan (surukleme) iptali calisiyor")

	# --- 3) HAYALET X: agaci olmayan hucrede isaret -> temizlik ---
	var ghost: Vector2i = base + Vector2i(9, 9)
	if not game._has_tree_at(ghost):
		game.designated_harvest_cells.append(ghost)
		game._prune_stale_designations()
		assert(not (game.designated_harvest_cells as Array).has(ghost), "hayalet temizlenmeli")
		print("[OK] hayalet X otomatik temizlik")

	# --- 4) TD-14 sentetik event: tus yokken hareket surukleme baslatmaz ---
	game._set_input_mode(1)
	var anchor := Vector2(300, 300)
	_press(anchor)
	_motion(anchor + Vector2(80, 80), false)   # tus YOK
	assert(not game._is_dragging, "tus basili degilken surukleme BASLAMAMALI")
	_motion(anchor + Vector2(90, 90), true)    # tus VAR
	assert(game._is_dragging, "tus basiliyken esik sonrasi surukleme baslamali")
	_release(anchor + Vector2(90, 90))
	assert(not game._is_dragging, "birakince surukleme bitmeli")
	print("[OK] TD-14: basili-tutma ile serbest-gezinme ayrimi")

	print("=== TUM GIRIS YOLU TESTLERI GECTI ===")
	quit()
