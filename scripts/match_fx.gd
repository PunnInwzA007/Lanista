class_name MatchFx
extends Control

## Lightweight procedural slash and blood overlay for the arena.

var _slashes: Array[Dictionary] = []
var _blood: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	if _slashes.is_empty() and _blood.is_empty():
		return
	for slash in _slashes:
		slash["life"] = float(slash["life"]) - delta
	for drop in _blood:
		drop["life"] = float(drop["life"]) - delta
		drop["y"] = float(drop["y"]) + delta * 28.0
	_slashes = _slashes.filter(func(item): return float(item["life"]) > 0.0)
	_blood = _blood.filter(func(item): return float(item["life"]) > 0.0)
	queue_redraw()


func strike(side: String, critical: bool = false) -> void:
	var width := float(size.x)
	var height := float(size.y)
	var center_x := width * 0.13 if side == "player" else width * 0.87
	var base_y := height * _random_range(0.34, 0.66)
	var count := 3 if critical else 1
	for index in count:
		var x := center_x + _random_range(-48.0, 48.0)
		var y := base_y + _random_range(-55.0, 55.0)
		var length := _random_range(40.0, 92.0)
		var angle := _random_range(-0.7, 0.7)
		_slashes.append({
			"a": Vector2(x - cos(angle) * length * 0.5, y - sin(angle) * length * 0.5),
			"b": Vector2(x + cos(angle) * length * 0.5, y + sin(angle) * length * 0.5),
			"life": 0.4 if not critical else 0.65,
			"max": 0.4 if not critical else 0.65,
			"critical": critical,
		})
	if critical:
		splatter(side)
	queue_redraw()


func splatter(side: String) -> void:
	var width := float(size.x)
	var height := float(size.y)
	var center_x := width * 0.13 if side == "player" else width * 0.87
	for _i in 6:
		_blood.append({
			"x": center_x + _random_range(-42.0, 42.0),
			"y": height * _random_range(0.36, 0.7),
			"radius": _random_range(2.0, 6.0),
			"life": _random_range(0.55, 1.0),
			"max": 1.0,
		})
	queue_redraw()


func _draw() -> void:
	for drop in _blood:
		var alpha := clampf(float(drop["life"]) / float(drop["max"]), 0.0, 1.0)
		draw_circle(Vector2(float(drop["x"]), float(drop["y"])), float(drop["radius"]), Color(0.45, 0.02, 0.02, alpha * 0.8))
	for slash in _slashes:
		var alpha := clampf(float(slash["life"]) / float(slash["max"]), 0.0, 1.0)
		var color := Color(0.95, 0.18, 0.12, alpha) if bool(slash["critical"]) else Color(0.9, 0.85, 0.72, alpha * 0.75)
		draw_line(slash["a"], slash["b"], color, 4.0 if bool(slash["critical"]) else 2.0, true)


func _random_range(from: float, to: float) -> float:
	return randf_range(from, to)
