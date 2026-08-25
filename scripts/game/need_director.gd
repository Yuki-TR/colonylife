class_name NeedDirector
extends RefCounted

# Milestone B / B06: kisisel ihtiyac niyet zinciri game.gd'den buraya tasindi.
# Sahip oldugu durum: intents (Colonist -> {"kind": StringName}) — kolonist
# depoya yururken/yerken normal is atanmasin diye kilit gorevi gorur.
# Zincir: ihtiyac onerisi -> niyet tescili -> varista tuketim -> temizlik.
# game.gd geriye donuk fasad sunar (game._personal_intents /
# game._try_start_personal_need / game._on_personal_action_finished /
# game._auto_designate_food_bush — autonomy/day_night/needs testleri korunur).

const MAX_AUTO_BUSH_DESIGNS := 2   # ayni anda kuyrukta bekleyen oto-yiyecek isi ustu

var intents: Dictionary = {}

# GameSession referansi (orchestrator).
# DIKKAT: `_g: Node` oldugundan `:=` tip cikarimi KULLANILMAZ (acik tip sart).
var _g: Node = null


func _init(game: Node = null) -> void:
	_g = game


## Ihtiyac onceligi: true donerse bu frame normal is verilmez.
func try_start_personal_need(c: Colonist) -> bool:
	if _g.raid_active and _g.raiders.size() > 0:
		return false   # akin sirasinda kisisel is durur; kac/savas oncelikli
	var action: StringName = c.request_personal_action(_g._is_night())
	match action:
		&"":
			return false
		&"eat":
			if not _g.stockpile.has_resource(&"food"):
				# depoda yemek yok: ac kolonist icin en yakin caliyi OTO tasarlama.
				# Zincir: tasarim -> HARVEST -> yere duser -> HAUL -> depo ->
				# sonraki ihtiyac dongusunde yer. RimWorld tarzi tam otomasyon.
				auto_designate_food_bush(c)
				return false
			var dest: Vector2i = _g.stockpile.get_center_cell()
			if dest == Vector2i(-1, -1):
				return false
			if dest == _g.world.world_to_cell(c.global_position):
				# zaten depoda: yerinde ye
				if _g.stockpile.withdraw(&"food", 1) > 0:
					intents[c] = {"kind": &"eat"}
					c.start_eating(1.8)
					return true
				return false
			c.move_to_cell(dest)
			# B3: yemek YURUYUS BITINCE dusulur (atomik tuketim). Yol yuruyen
			# kolonist manuel emir/olum/load ile kesilirse depo etkilenmez;
			# eski kodda yoldan once dusulen yemek buharlasiyordu.
			if c.state == Colonist.State.MOVING:
				intents[c] = {"kind": &"eat"}
				return true
			return false
		&"sleep":
			# v1: yerinde uyur (yatak objesi sonraki faza)
			intents[c] = {"kind": &"sleep"}
			c.start_sleeping(4.0)
			return true
	return false


func on_personal_action_finished(action: StringName, c: Colonist) -> void:
	intents.erase(c)


## Kolonist vardi: yemek niyeti varsa (depoya yemek icin yurume) burada
## tamamlanir. B3: yemek VARINCA dusulur; depo bu arada bosaldiysa kimse
## zarar etmez, niyet duser, sonraki dongu zinciri yeniden kurar.
func on_arrived_eat_intent(c: Colonist) -> void:
	if not intents.has(c):
		return
	if (intents[c] as Dictionary).get("kind") != &"eat":
		return
	intents.erase(c)
	if _g.stockpile.withdraw(&"food", 1) > 0:
		c.start_eating(1.8)


## Ac kolonist + bos depo: en yakin ulasilabilir caliyi oyuncu emri gibi tasarlar.
## Mekanizma yeniden kullanimi: HARVEST + HAUL zaten var; burada yalniz tetik var.
## Cift tasari engeli: mevcut tasarim listesi + is kuyrugu kontrolu.
func auto_designate_food_bush(c: Colonist) -> void:
	var pending_harvest := 0
	for j: Job in _g.job_manager.get_pending_jobs():
		if j.type == Job.Type.HARVEST:
			pending_harvest += 1
	if pending_harvest >= MAX_AUTO_BUSH_DESIGNS:
		return   # yiyecek zinciri zaten calisiyor
	var cpos: Vector2 = c.global_position
	var bushes: Array = []
	for o: WorldObject in _g.world_objects:
		if o.object_type == WorldObject.ObjectType.BUSH \
				and not (_g.designated_harvest_cells as Array).has(o.cell) \
				and not _g._is_unreachable("harvest:" + str(o.cell)) \
				and _g.job_manager.find_harvest_by_tree(o.cell) == null:
			bushes.append(o)
	bushes.sort_custom(func(a: WorldObject, b: WorldObject) -> bool:
		return a.global_position.distance_squared_to(cpos) \
			< b.global_position.distance_squared_to(cpos))
	for o: WorldObject in bushes:
		var before: int = _g.job_manager.get_job_count()
		_g._create_harvest_job(o)
		if _g.job_manager.get_job_count() > before:
			_g.designated_harvest_cells.append(o.cell)
			_g.redraw_overlays()
			_g._remote_log("oto-forage: cali tasarim " + str(o.cell))
			return   # dongu basina bir tane: taskinligi onler
