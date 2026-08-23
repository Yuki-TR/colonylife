extends SceneTree

# Faz 2 otonomi entegrasyon testi:
# Gercek game.tscn sahneinde kolonistler ihtiyaclarini kendileri karsilar mi?
# 1) depo bosken ac kolonist yemez (kilitlenmez)
# 2) depoya food konunca -> yurur, yer, hunger artar, stok azalir
# 3) yorgun kolonist yerinde uyur, rest artar

func _wait_state(c: Colonist, target: int, max_frames: int) -> bool:
	var i := 0
	while c.state != target and i < max_frames:
		await physics_frame
		i += 1
	return c.state == target


func _init() -> void:
	print("=== Otonomi entegrasyon testi ===")

	var scene_packed: PackedScene = load("res://scenes/game.tscn")
	if scene_packed == null:
		print("[FAIL] Sahne yuklenemedi")
		quit(1)
		return
	var game: Node = scene_packed.instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame

	var colonists: Array = game.colonists
	var stockpile = game.stockpile
	assert(colonists.size() >= 3, "3 kolonist spawn olmali")
	var a: Colonist = colonists[0]
	var b: Colonist = colonists[1]
	var c: Colonist = colonists[2]

	# --- 1) bos depoda ac kolonist YEMEZ ama kilitle de olmaz ---
	a.needs.hunger = 5.0
	a.needs.rest = 100.0
	var i := 0
	while i < 180 and not stockpile.has_resource(&"food"):
		assert(a.state != Colonist.State.EATING, "bos depoyla yemek baslamamali")
		await physics_frame
		i += 1
	assert(a.state != Colonist.State.EATING, "hala yemiyor olmali")
	assert(not game._personal_intents.has(a), "basarisiz niyet temizlenmeli")
	print("[OK] bos depo: yemeye tesebbus yok, kilit yok")

	# --- 2) depo doldurulunca otonom yeme dongusu ---
	# Not: bolum 1'deki oto-forage zinciri bu sirada depoya yiyecek biriktirmis
	# olabilir; dogru degisken "bizim yatirimimizdan sonra NET dusus"tur.
	b.needs.hunger = 100.0
	c.needs.hunger = 100.0
	stockpile.deposit(&"food", 6)
	var stock_after_deposit := int(stockpile.inventory.get(&"food", 0))
	var hunger_before: float = a.needs.hunger
	var reached := await _wait_state(a, Colonist.State.EATING, 900)
	assert(reached, "yemek bulundu; kolonist EATING'e gecmeli")
	# yemek bitene dek bekle (sure + guvenlik payi)
	i = 0
	while a.state == Colonist.State.EATING and i < 600:
		await physics_frame
		i += 1
	assert(a.state != Colonist.State.EATING, "yemek bitmeli")
	assert(a.needs.hunger > hunger_before, "yedikten sonra hunger ARTMALI")
	var stock_final := int(stockpile.inventory.get(&"food", 0))
	assert(stock_final < stock_after_deposit,
		"depodan food dusmeli (%d -> %d)" % [stock_after_deposit, stock_final])
	assert(not game._personal_intents.has(a), "niyet tamamlandiktan sonra temiz")
	print("[OK] otonom yeme: depodan alindi, hunger artti")

	# --- 3) otonom uyku (yerinde) ---
	b.needs.rest = 5.0
	b.needs.hunger = 90.0
	var slept := await _wait_state(b, Colonist.State.SLEEPING, 300)
	assert(slept, "yorgun kolonist SLEEPING'e gecmeli")
	var rest_before: float = b.needs.rest
	i = 0
	while b.state == Colonist.State.SLEEPING and i < 700:
		await physics_frame
		i += 1
	assert(b.state != Colonist.State.SLEEPING, "uyku bitmeli")
	assert(b.needs.rest > rest_before, "uyuyunca rest ARTMALI")
	print("[OK] otonom uyku: yerinde uyudu, rest artti")

	print("=== TUM OTONOMI TESTLERI GECTI ===")
	quit()
