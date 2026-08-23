extends SceneTree

# Not: Yeni class_name global adini burada KULLANMA, preload ile bagla
const RDB := preload("res://scripts/game/resource_db.gd")


func _init() -> void:
	print("=== ResourceDB Testi ===")

	# 1) Uc tanim yuklenmeli, id'ler dogru
	var wood = RDB.get_def(&"wood")
	assert(wood != null, "wood tanimi null olmamali")
	assert(wood.id == &"wood", "wood id yanlis")
	var stone = RDB.get_def(&"stone")
	assert(stone != null, "stone tanimi null olmamali")
	assert(stone.id == &"stone", "stone id yanlis")
	var food = RDB.get_def(&"food")
	assert(food != null, "food tanimi null olmamali")
	assert(food.id == &"food", "food id yanlis")
	print("[OK] get_def wood/stone/food")

	# 2) Bilinmeyen id davranisi
	assert(RDB.get_def(&"unknown") == null, "unknown icin null donmeli")
	assert(RDB.has_def(&"unknown") == false, "has_def unknown false olmali")
	assert(RDB.color_for(&"unknown") == Color.MAGENTA, "bilinmeyen renk MAGENTA olmali")
	assert(RDB.display_name(&"unknown") == "?", "bilinmeyen isim '?' olmali")
	print("[OK] bilinmeyen id davranisi")

	# 3) Renk tres dosyasindan okunmali
	assert(RDB.color_for(&"wood") == Color(0.55, 0.35, 0.15, 1), "wood rengi tres ile ayni olmali")
	assert(RDB.color_for(&"stone") == Color(0.55, 0.55, 0.58, 1), "stone rengi tres ile ayni olmali")
	assert(RDB.color_for(&"food") == Color(0.82, 0.35, 0.25, 1), "food rengi tres ile ayni olmali")
	assert(RDB.display_name(&"stone") == "Stone", "stone display_name yanlis")
	print("[OK] tres'ten renk/isim okuma")

	# 4) all_ids (Faz 3 ile plank eklendi)
	var ids: Array = RDB.all_ids()
	assert(ids.size() == 4, "all_ids 4 elemanli olmali")
	assert(ids.has(&"wood"), "all_ids wood icermeli")
	assert(ids.has(&"stone"), "all_ids stone icermeli")
	assert(ids.has(&"food"), "all_ids food icermeli")
	assert(ids.has(&"plank"), "all_ids plank icermeli")
	print("[OK] all_ids")

	print("=== RESOURCE DB TESTLERI BASARILI ===")
	quit()
