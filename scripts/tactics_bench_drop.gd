class_name TacticsBenchDrop
extends PanelContainer

## Drop area for sending a starter off the grid to the bench.

var camp_screen


func _can_drop_data(_at_position: Vector2, data) -> bool:
	if camp_screen == null or not data is Dictionary:
		return false
	var valid := str(data.get("kind", "")) == "fighter" and str(data.get("origin", "")) == "slot"
	self_modulate = Color(0.55, 1.0, 0.55, 1.0) if valid else Color(1.0, 0.45, 0.4, 1.0)
	return valid


func _drop_data(_at_position: Vector2, data) -> void:
	self_modulate = Color(1, 1, 1, 1)
	if camp_screen != null:
		camp_screen.on_tactics_bench_drop(data)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		self_modulate = Color(1, 1, 1, 1)
