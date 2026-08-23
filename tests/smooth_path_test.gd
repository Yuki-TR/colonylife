extends SceneTree


func _init() -> void:
	print("=== Smooth path + selection bar test ===")
	var world := WorldGrid.new()
	world.map_size = Vector2i(50, 50)
	root.add_child(world)
	await physics_frame

	# 3x3 blok: çapraz lüzumu
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			world.set_cell_type(Vector2i(25 + dx, 25 + dy), 1)

	# 1) Ham A* path octile (kare kare) — bir sürü nokta var
	var raw: Array[Vector2i] = world.pathfinder.get_path(
		Vector2i(23, 28), Vector2i(28, 23)
	)
	print("[INFO] Raw A* kare sayısı: ", raw.size())
	assert(raw.size() > 5, "Raw path beklenenden kısa")

	# 2) Smooth (string-pull) çok daha az nokta, sadece köşeler
	var smooth: PackedVector2Array = world.get_smooth_path(
		Vector2i(23, 28), Vector2i(28, 23)
	)
	print("[INFO] Smooth kare sayısı: ", smooth.size())
	assert(smooth.size() < raw.size(), "Smooth raw'dan küçük olmalı")
	print("[OK] Smooth path daha kısa, raw: ", raw.size(), " / smooth: ", smooth.size())

	# 3) Smooth dünya koordinatlarına çevirip bağlantılı mı?
	for i in range(1, smooth.size()):
		var a: Vector2 = world.cell_to_world(smooth[i - 1])
		var b: Vector2 = world.cell_to_world(smooth[i])
		var d: float = a.distance_to(b)
		assert(d >= 32.0, "İki nokta arası min 1 tile olmalı, bulundu: %f" % d)
	print("[OK] Smooth segmentler >= 1 tile uzakta")

	# 4) Engel olan tile'a giden yol boş
	var blocked_path: PackedVector2Array = world.get_smooth_path(
		Vector2i(40, 40), Vector2i(25, 25)
	)
	assert(blocked_path.size() == 0, "Engel hedefe yol")
	print("[OK] Engel hedefe yol yok")

	# 5) Selection / signal flow
	var colonist := Colonist.new()
	colonist.initialize(world, Vector2i(0, 0))
	root.add_child(colonist)
	await physics_frame

	var emitted := {"count": 0, "last": false}
	colonist.selected_changed.connect(func(is_sel, _who) -> void:
		emitted["count"] += 1
		emitted["last"] = is_sel
	)

	colonist.select()
	assert(emitted["count"] == 1, "Select bir kez sinyal emit etmeli")
	assert(emitted["last"] == true, "Sinyal true olmalı")
	colonist.deselect()
	assert(emitted["count"] == 2, "Deselect de bir kez sinyal emit etmeli")
	print("[OK] selected_changed sinyali doğru")

	# 6) Segment tabanlı hareket (adım sayısı):
	colonist.move_to_cell(Vector2i(28, 23))
	# Yolu başlat: ham A* path'i de benim text'te olduğu gibi uzun olacak
	await physics_frame
	# Bu yeter — State.MOVING
	assert(colonist.state == Colonist.State.MOVING, "Hareket başladı")
	print("[OK] Segmental hareket baslatildi, waypoints=%d" % colonist._waypoints.size())

	print("=== TUM smooth + selection testleri gecti ===")
	quit()
