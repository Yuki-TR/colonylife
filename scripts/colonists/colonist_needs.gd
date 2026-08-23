class_name ColonistNeeds
extends RefCounted

signal needs_changed()
signal critical_need(kind: StringName)

const MAX: float = 100.0
const HUNGER_RATE: float = 2.0   # saniyede azalan miktar
const REST_RATE: float = 1.5
const MOOD_RECOVERY: float = 1.0
const MOOD_DECAY_HUNGRY: float = 3.0
const MOOD_DECAY_TIRED: float = 2.0
const THRESHOLD_LOW: float = 30.0
const THRESHOLD_CRITICAL: float = 10.0
# FAZ 7: gece erken uyku esigi — kritikten (10) yuksek, gunluk yorgunluk esiginden
# (30) tok; gece kolonist daha az yorgunken uyumayi tercih eder.
const REST_NIGHT_THRESHOLD: float = 55.0

var hunger: float = MAX
var rest: float = MAX
var mood: float = MAX

# Kritik eşiğe ilk inişte bir kez emit kontrolü (kind -> duyuruldu mu)
var _critical_announced := {&"hunger": false, &"rest": false}


func tick(delta: float) -> void:
	hunger = max(0.0, hunger - HUNGER_RATE * delta)
	rest = max(0.0, rest - REST_RATE * delta)

	# Mood etkileri
	if hunger < THRESHOLD_LOW or rest < THRESHOLD_LOW:
		var decay := 0.0
		if hunger < THRESHOLD_LOW:
			decay += MOOD_DECAY_HUNGRY
		if rest < THRESHOLD_LOW:
			decay += MOOD_DECAY_TIRED
		mood = max(0.0, mood - decay * delta)
	else:
		mood = min(MAX, mood + MOOD_RECOVERY * delta)

	_update_critical(&"hunger", hunger)
	_update_critical(&"rest", rest)
	needs_changed.emit()


func eat(amount: float) -> void:
	hunger = min(MAX, hunger + amount)
	_update_critical(&"hunger", hunger)
	needs_changed.emit()


func sleep(amount: float) -> void:
	rest = min(MAX, rest + amount)
	_update_critical(&"rest", rest)
	needs_changed.emit()


func _update_critical(kind: StringName, value: float) -> void:
	# Eşiğin altına ilk inişte bir kez emit; toparlanınca bayrak sıfırlanır.
	if value < THRESHOLD_CRITICAL:
		if not _critical_announced[kind]:
			_critical_announced[kind] = true
			critical_need.emit(kind)
	else:
		_critical_announced[kind] = false


func is_hungry() -> bool:
	return hunger < THRESHOLD_LOW


func is_tired() -> bool:
	return rest < THRESHOLD_LOW


## FAZ 7: gece tercihli erken uyku onerisi. Esigin sahibi burasi (tek sahip
## ilkesi); game gece bilgisini asagi gecirir, kolonist/needs karari verir.
func wants_night_sleep() -> bool:
	return rest < REST_NIGHT_THRESHOLD


func is_critical() -> bool:
	return hunger < THRESHOLD_CRITICAL or rest < THRESHOLD_CRITICAL


func get_overall() -> float:
	return (hunger + rest + mood) / 3.0


func to_dict() -> Dictionary:
	return {"hunger": hunger, "rest": rest, "mood": mood}


func from_dict(d: Dictionary) -> void:
	hunger = d.get("hunger", MAX)
	rest = d.get("rest", MAX)
	mood = d.get("mood", MAX)
	# Yükleme sonrası yanlış tetikleme olmasın: bayraklar mevcut değere göre kurulur.
	_critical_announced[&"hunger"] = hunger < THRESHOLD_CRITICAL
	_critical_announced[&"rest"] = rest < THRESHOLD_CRITICAL
