class_name DamageWindow
extends RefCounted
## Exact five-second DPS window. Expire samples as damage is logged even when F3 is closed.

const SECONDS: float = 5.0

var _samples: Array[Vector2] = []
var _first: int = 0
var _total: float = 0.0


func add(t: float, amount: float) -> void:
	_expire(t)
	var sample: Vector2 = Vector2(t, amount)
	_samples.append(sample)
	_total += sample.y


func dps(now: float) -> float:
	_expire(now)
	return _total / SECONDS


func _expire(now: float) -> void:
	while _first < _samples.size() and _samples[_first].x < now - SECONDS:
		_total -= _samples[_first].y
		_first += 1
	if _first == _samples.size():
		_samples.clear()
		_first = 0
		_total = 0.0
	elif _first >= 128 and _first * 2 >= _samples.size():
		_samples = _samples.slice(_first)
		_first = 0
