class_name TimeManager
extends Node

signal speed_changed(speed: float)
signal paused_changed(is_paused: bool)

enum Speed {
	PAUSE = 0,
	X1 = 1,
	X2 = 2,
	X3 = 3,
}

var _speed: Speed = Speed.X1
var _is_paused: bool = false


func get_speed() -> Speed:
	return _speed


func get_time_scale() -> float:
	if _is_paused:
		return 0.0
	match _speed:
		Speed.X1: return 1.0
		Speed.X2: return 2.0
		Speed.X3: return 3.0
		_: return 0.0


func set_speed(s: Speed) -> void:
	_speed = s
	_is_paused = (s == Speed.PAUSE)
	speed_changed.emit(get_time_scale())
	paused_changed.emit(_is_paused)


func toggle_pause() -> void:
	if _is_paused:
		set_speed(Speed.X1)
	else:
		set_speed(Speed.PAUSE)


func cycle_speed() -> void:
	match _speed:
		Speed.PAUSE: set_speed(Speed.X1)
		Speed.X1: set_speed(Speed.X2)
		Speed.X2: set_speed(Speed.X3)
		Speed.X3: set_speed(Speed.PAUSE)


func is_paused() -> bool:
	return _is_paused


func scaled_delta(delta: float) -> float:
	return delta * get_time_scale()
