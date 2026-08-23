extends SceneTree

# Otonom yiyecek zinciri testi: depoda yemek yokken ac kolonist
# caliyi OTO tasarlamali -> hasat -> yere duser -> HAUL -> depo -> yeme.
# RimWorld tarzi otomasyonun kopuk halkasi burada kapanir.
#
# NOT: isi hem kuyrukta hem kolonistin elinde arariz — is kurulumundan
# sonraki ilk frame'de atama yapilip kuyruktan cikabilir.

func _bul_cali_isi(game: Node) -> Job:
	for j in game.job_manager.get_pending_jobs():
		if j.type == Job.Type.HARVEST and j.harvest_target != null \
				and j.harvest_target.object_type == WorldObject.ObjectType.BUSH:
			return j
	for c in game.colonists:
		var j: Job = c.current_job
		if j != null and j.type == Job.Type.HARVEST and j.harvest_target != null \
				and j.harvest_target.object_type == WorldObject.ObjectType.BUSH:
			return j
	return null


func _init() -> void:
	print("=== Otonom yiyecek zinciri testi ===")
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame

	# 1) depodaki tum yemegi cek: bos depo senaryosu
	while int(game.stockpile.withdraw(&"food", 99)) > 0:
		pass
	assert(not game.stockpile.has_resource(&"food"), "depoda yemek kalmamali")

	# 2) bir kolonisti acliga terk et
	var c: Colonist = game.colonists[0]
	c.needs.hunger = 10.0   # THRESHOLD_LOW alti -> is_hungry

	# 3) oto-tasarim: kisa surede cali HARVEST isi gorunmeli (kuyruk ya da elde)
	var bush_job := _bul_cali_isi(game)
	var i := 0
	while i < 180 and bush_job == null:
		await physics_frame
		bush_job = _bul_cali_isi(game)
		i += 1
	assert(bush_job != null, "oto-forage: cali hasat isi kurulmali")
	assert((game.designated_harvest_cells as Array).has(bush_job.harvest_target.cell),
		"tasarim isareti de konmali")
	print("[OK] ac kolonist caliyi oto tasarladi: %s" % str(bush_job.harvest_target.cell))

	# 4) tam zincir: depoya yemek donene kadar bekle (ust sinir ~40 sn sim)
	i = 0
	var food_doner := false
	while i < 2400:
		await physics_frame
		if game.stockpile.has_resource(&"food"):
			food_doner = true
			break
		i += 1
	assert(food_doner, "hasat+haul sonrasi depoya yemek donmeli")
	print("[OK] cali -> yere esya -> depo: yemek geri geldi")

	# 5) yeme adimi: hunger'i yeniden dusurup otonom yeme ile toparlanmali
	c.needs.hunger = 10.0
	i = 0
	var yedi := false
	while i < 2400:
		await physics_frame
		if c.needs.hunger > 30.0:
			yedi = true
			break
		i += 1
	assert(yedi, "kolonist depodan otonom yemeli, hunger toparlanmali")
	print("[OK] kolonist otonom olarak yedi (hunger %.0f -> %.0f)" % [10.0, c.needs.hunger])

	print("=== TUM OTONOM YIYECEK TESTLERI GECTI ===")
	quit()
