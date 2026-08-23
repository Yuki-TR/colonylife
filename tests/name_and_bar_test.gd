extends SceneTree

# NameGenerator determinizmi + ColonistBar ihtiyac barlari smoke testi

const NameGeneratorScript: GDScript = preload("res://scripts/colonists/name_generator.gd")
const ColonistBarScript: GDScript = preload("res://scripts/hud/colonist_bar.gd")


func _init() -> void:
	print("=== Name ve Bar testi ===")

	# 1) pick determinizmi
	var rng_a := RandomNumberGenerator.new()
	rng_a.seed = 12345
	var rng_b := RandomNumberGenerator.new()
	rng_b.seed = 12345
	for i in range(5):
		var a: String = NameGeneratorScript.pick(rng_a)
		var b: String = NameGeneratorScript.pick(rng_b)
		assert(a == b, "Ayni seed ayni isim uretmeli")
		assert(a != "", "Isim bos olmamali")
	print("[OK] pick: ayni seed birebir ayni dizi (5 cagri)")

	# 2) pick_unique benzersizligi
	var rng_u := RandomNumberGenerator.new()
	rng_u.seed = 777
	var taken: Array[String] = [NameGeneratorScript.NAMES[0]]
	var results: Array[String] = []
	for i in range(40):
		var n: String = NameGeneratorScript.pick_unique(rng_u, taken)
		assert(not taken.has(n), "Alinmis isim tekrar uretilmemeli")
		results.append(n)
		taken.append(n)
	var unique_check := {}
	for n in results:
		unique_check[n] = true
	assert(unique_check.size() == 40, "40 cagri tamamen benzersiz olmali")
	print("[OK] pick_unique: onceden alinmis isim uretilmedi, 40/40 benzersiz")

	# 3) Bar smoke
	var grid: WorldGrid = WorldGrid.new()
	grid.map_size = Vector2i(10, 10)
	root.add_child(grid)
	await physics_frame

	var c: Colonist = Colonist.new()
	c.initialize(grid, Vector2i(2, 2))
	root.add_child(c)

	var bar: Control = ColonistBarScript.new()
	root.add_child(bar)
	bar.register_colonist(c)
	await physics_frame
	await physics_frame
	assert(bar.colonist_buttons.size() == 1, "Buton kaydi yapilmali")

	c.needs.hunger = 40.0
	bar.queue_redraw()
	await physics_frame
	print("[OK] Bar smoke: kayit + redraw hatasiz (hunger=40)")

	print("=== TUM NAME/BAR TESTLERI GECTI ===")
	quit()
