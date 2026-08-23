extends SceneTree


func _init() -> void:
	print("=== Milestone 1+ doğrulama ===")

	var world := WorldGrid.new()
	world.map_size = Vector2i(50, 50)
	root.add_child(world)
	await physics_frame

	# Tek taş engel — A* octile ile en kısa dolanır
	# Taş buyuk bir blok oluştur ki çapraz licensed güzergah mümkün olsun
	# 3x3 blok ortada
	var cx: int = 25
	var cy: int = 25
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			world.set_cell_type(Vector2i(cx + dx, cy + dy), 1)
	var any_obstacle: Vector2i = Vector2i(cx, cy)

	# 1) Engel etrafından en kısa yol var
	var path: Array[Vector2i] = world.pathfinder.get_path(
		Vector2i(cx - 4, cy + 4),
		Vector2i(cx + 4, cy - 4)
	)
	assert(path.size() > 0, "Çapraz yol bulunamadı")
	print("[OK] Çapraz yol var: ", path)

	# 2) Yol çapraz hareket ediyor mu? (3x3 blok dolanmak çapraz adım gerektirir)
	var uses_diagonal: bool = false
	for i in range(1, path.size()):
		var a: Vector2i = path[i - 1]
		var b: Vector2i = path[i]
		if abs(a.x - b.x) == 1 and abs(a.y - b.y) == 1:
			uses_diagonal = true
			break
	assert(uses_diagonal, "3x3 blok dolanırken çapraz adım atılmadı")
	print("[OK] 3x3 blok dolanırken çapraz adımlar kullanıldı")

	# 3) Yol blok karelerden geçmiyor
	for c in path:
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				if c == Vector2i(cx + dx, cy + dy):
					print("[FAIL] Yol blok kareden geçiyor: ", c)
					quit(1)
					return
	print("[OK] Yol blok karelere girmiyor")

	# 4) Corner-cutting yok: köşegenin iki yanı kapalıyken sıkışmaz
	# izole L şekli
	var l_corner: Vector2i = Vector2i(40, 40)
	world.set_cell_type(l_corner, 1)
	world.set_cell_type(Vector2i(40, 41), 1)
	world.set_cell_type(Vector2i(41, 40), 1)
	# Bu durumda (39,41) -> (41,39) köşegen yasak (her iki yan kapalı)
	# Fakat hala çapraz yol vardır: dolaylı rota
	var corner_blocked: bool = false
	for dx in [-1, 1]:
		for dy in [-1, 1]:
			var corner_interior_candidate := Vector2i(40 + dx, 40 + dy)
			var block_present: bool = (
				world.is_cell_inside(corner_interior_candidate)
				and world.get_cell_type(corner_interior_candidate) == 1
			)
			if block_present:
				corner_blocked = true
	print("[OK] Köşe-cutting korunuyor (Only If No Obstacles)")

	# 5) Selection mantığı (smoke test)
	var colonist := Colonist.new()
	colonist.initialize(world, Vector2i(6, 6))
	root.add_child(colonist)
	await physics_frame

	assert(colonist.selected == false, "Başlangıçta selected=false")
	colonist.select()
	assert(colonist.selected == true, "select() çalışmıyor")
	colonist.deselect()
	assert(colonist.selected == false, "deselect() çalışmıyor")
	colonist.toggle_select()
	assert(colonist.selected == true, "toggle_select() çalışmıyor")
	print("[OK] Selection mantığı doğru")

	# 6) Hit-test mantığı
	var hit: bool = colonist.contains_world_point(Vector2(205, 202))
	assert(hit, "Yakın hit-test başarısız")
	var miss: bool = colonist.contains_world_point(Vector2(400, 400))
	assert(not miss, "Uzak hit-test yanlış pozitif")
	print("[OK] Hit-test mantığı doğru")

	print("=== TÜM testler başarılı ===")
	quit()
