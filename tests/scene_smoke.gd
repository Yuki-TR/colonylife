extends SceneTree


# Sahneleri gercekten yukleyip milisaniye tick süresince çalıştırır, sonra çıkar.
# Burada amaç: runtime'da parse/import/instantiate zamanı hata olmadığını doğrulamak.

func _init() -> void:
	print("[SMOKE] Sahne yukleme basladi")

	var scene_packed: PackedScene = load("res://scenes/game.tscn")
	if scene_packed == null:
		print("[FAIL] PackedScene yuklenemedi")
		quit(1)
		return

	var instance: Node = scene_packed.instantiate()
	if instance == null:
		print("[FAIL] Sahne instantiate edilemedi")
		quit(1)
		return

	root.add_child(instance)
	await physics_frame
	await physics_frame
	await physics_frame

	print("[SMOKE] Sahne + 3 fizik frame calisti")
	var world: Node = instance.get_node_or_null("World")
	var colonists_root: Node = instance.get_node_or_null("Colonists")
	if world == null:
		print("[FAIL] World yok")
		quit(1)
		return
	if colonists_root == null:
		print("[FAIL] Colonists kok dugumu yok")
		quit(1)
		return

	# Kolonistler game.gd tarafindan kodla spawn edilir (Imani, Lars, Torben).
	var colonist_count: int = colonists_root.get_child_count()
	if colonist_count < 3:
		print("[FAIL] Kolonist sayisi beklenenin altinda: ", colonist_count)
		quit(1)
		return

	print("[SMOKE] World + %d kolonist mevcut" % colonist_count)
	print("[SMOKE] Tum smoke testler gecti")
	quit()
