extends SceneTree

# Faz 5 kabul: gocmen eventi + koloni siniri + coklu kolonist smoke.

func _init() -> void:
	print("=== Koloni buyumesi testi ===")
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame

	var ilk: int = game.colonists.size()
	assert(ilk == 3, "3 kolonistle baslar")

	# gocmenler gelsin
	game._spawn_migrant()
	game._spawn_migrant()
	assert(game.colonists.size() == 5, "2 gocmen eklendi")

	# isimler benzersiz
	var names: Array[String] = []
	for c in game.colonists:
		names.append(c.display_name)
	var uniq := {}
	for n in names:
		uniq[n] = true
	assert(uniq.size() == names.size(), "isimler benzersiz olmali")

	# sinir: 12'ye kadar doldur, sonra eklemesin
	for i in range(20):
		game._spawn_migrant()
	assert(game.colonists.size() == game.MAX_COLONISTS,
		"sinir MAX_COLONISTS olmali, oldu: %d" % game.colonists.size())
	print("[OK] gocmen + sinir (12) + benzersiz isim")

	# coklu kolonist smoke: hepsi ihtiyac tick'leyip durum makinesinde kalmali
	for i in range(90):
		await physics_frame
	for c in game.colonists:
		assert(c.state in [0, 1, 2, 3, 4], "gecerli state")
		assert(c.needs.hunger <= 100.0, "ihtiyaclari isliyor")
	print("[OK] 12 kolonist x 90 frame smoke: hata yok")

	print("=== TUM BUYUME TESTLERI GECTI ===")
	quit()
