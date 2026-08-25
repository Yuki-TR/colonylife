class_name RaidDirector
extends RefCounted

# Milestone B / B04: akin (raid) yonetimi game.gd'den buraya tasindi.
# Sahip oldugu durum: raid_active + timer + raiders listesi.
# Dongu: akin sayaci akar (oyun-zamaninda), dogar, dogarken kaç/savas tepkisi,
# bitince saflar temizlenir ve periyot yeniden kurulur.
# game.gd geriye donuk fasad sunar (game.raid_active / game.raiders /
# game._raid_timer / game._start_raid / game._on_raider_died —
# testler ve SaveSystem ayni imzalari kullanmaya devam eder).

const RAID_FIRST := 240.0   # ilk akin zamani (oyun-saniyesi)
const RAID_PERIOD := 300.0  # sonraki akinlar arasi sure

var raid_active := false
var timer: float = RAID_FIRST
var raiders: Array[Raider] = []

# GameSession referansi (orchestrator). Dunya/kolonist/yardimcilara `_g.`
# uzerinden erisir (tek yon: RaidDirector -> Game).
# DIKKAT: `_g: Node` oldugundan `:=` tip cikarimi KULLANILMAZ (acik tip sart).
var _g: Node = null


func _init(game: Node = null) -> void:
	_g = game


## Oyun-zamani tiki: pause'ta sayac durur.
func tick(delta: float) -> void:
	var scale: float = _g.time_manager.get_time_scale()
	if scale <= 0.0:
		return
	if not raid_active:
		timer -= delta * scale
		if timer <= 0.0:
			start()
	else:
		raiders = raiders.filter(func(r: Raider) -> bool:
			return is_instance_valid(r) and r.hp > 0)
		if raiders.size() == 0 or _g.colonists.size() == 0:
			raid_active = false
			timer = RAID_PERIOD
			for r: Raider in raiders:
				if is_instance_valid(r):
					r.queue_free()
			raiders.clear()
			if _g.autosave_label != null and _g.colonists.size() > 0:
				_g.autosave_label.text = "akin puskurtuldu!"
		else:
			react_colonists()


## Harita kenarindan kolonist sayisina bagli dusman dogarir.
func start() -> void:
	if _g.colonists.size() == 0:
		return
	raid_active = true
	var count: int = 1 + int(_g.colonists.size() / 4)
	for i in range(count):
		var cell: Vector2i = _g._edge_cell()
		if cell.x < 0:
			continue
		var r := Raider.new()
		r.game_time_scale_getter = func() -> float: return _g.time_manager.get_time_scale()
		r.setup(_g.world, cell)
		_g.add_child(r)
		r.died.connect(_g._on_raider_died)
		raiders.append(r)
	if _g.autosave_label != null:
		_g.autosave_label.text = "AKIN! %d dusman" % raiders.size()
	_g._remote_log("RAID basladi: %d dusman" % raiders.size())
	if _g.events != null:
		_g.events.raid_started.emit(raiders.size())   # B08


func on_raider_died(r: Raider) -> void:
	raiders.erase(r)


## Kac / savas kararlari (brave olanlar saldirir, digerleri kacar).
func react_colonists() -> void:
	var now: float = _g._now_sec()
	for c: Colonist in _g.colonists:
		if not is_instance_valid(c) or c.is_dead():
			continue
		var nearest: Node2D = null
		var nd := INF
		for r: Raider in raiders:
			if not is_instance_valid(r):
				continue
			var d: float = c.global_position.distance_squared_to(r.global_position)
			if d < nd:
				nd = d
				nearest = r
		if nearest == null:
			continue
		var dist: float = sqrt(nd)
		if c.brave:
			if c.state != Colonist.State.FIGHTING and c.current_job == null:
				c.start_fighting(nearest)
		elif dist < 200.0 and now > c.fleeing_until and c.state != Colonist.State.MOVING:
			var flee: Vector2i = flee_cell_for(c, nearest)
			if flee.x >= 0:
				c.move_to_cell(flee)
				c.fleeing_until = now + 2.0


## Tehlikeden en uzak yurunebilir hucre (yakin cevede).
func flee_cell_for(c: Colonist, threat: Node2D) -> Vector2i:
	var from_c: Vector2i = _g.world.world_to_cell(c.global_position)
	var tcell: Vector2i = _g.world.world_to_cell(threat.global_position)
	var best := Vector2i(-1, -1)
	var best_d := -1
	for dx in range(-5, 6):
		for dy in range(-5, 6):
			var cand: Vector2i = from_c + Vector2i(dx, dy)
			if not _g.world.is_walkable(cand):
				continue
			var d: int = (cand.x - tcell.x) * (cand.x - tcell.x) \
				+ (cand.y - tcell.y) * (cand.y - tcell.y)
			var walk_d: int = absi(dx) + absi(dy)
			if d > best_d and walk_d <= 7:
				best_d = d
				best = cand
	return best
