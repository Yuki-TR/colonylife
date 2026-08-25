class_name MigrationDirector
extends RefCounted

# Milestone B / B05: gocmen periyodu game.gd'den buraya tasindi.
# Sahip oldugu durum: timer + kolonist ust siniri (MAX_COLONISTS).
# game.gd geriye donuk fasad sunar (game._migration_timer / game.MAX_COLONISTS /
# game._spawn_migrant — migration_test ve SaveSystem ayni imzalari kullanir).

const MIGRATION_PERIOD := 90.0   # oyun-saniyesi
const MAX_COLONISTS := 12

var timer: float = MIGRATION_PERIOD

# GameSession referansi (orchestrator).
# DIKKAT: `_g: Node` oldugundan `:=` tip cikarimi KULLANILMAZ (acik tip sart).
var _g: Node = null


func _init(game: Node = null) -> void:
	_g = game


## Oyun-zamani tiki: pause'ta sayac durur; koloni doluysa tik yok.
func tick(delta: float) -> void:
	var scale: float = _g.time_manager.get_time_scale()
	if scale <= 0.0:
		return
	if _g.colonists.size() >= MAX_COLONISTS:
		return
	timer -= delta * scale
	if timer <= 0.0:
		timer = MIGRATION_PERIOD
		spawn_migrant()


## Harita kenarindan yeni yerlesimci gelir.
func spawn_migrant() -> void:
	if _g.colonists.size() >= MAX_COLONISTS:
		return
	var cell: Vector2i = _g._edge_cell()
	if cell.x < 0:
		return
	var taken: Array[String] = []
	for c: Colonist in _g.colonists:
		taken.append(c.display_name)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var nm: String = NameGenerator.pick_unique(rng, taken)
	var colors: Array[Color] = _g.BODY_COLORS
	var c2: Colonist = _g._spawn_colonist(nm, colors[_g.colonists.size() % colors.size()], cell)
	c2.brave = (randi() % 100) < 35   # yeni gelen icin tek zar (load'da ZAR ATILMAZ)
	if _g.autosave_label != null:
		_g.autosave_label.text = "Yeni gocmen: %s" % nm
	_g._remote_log("gocmen geldi: " + nm)
