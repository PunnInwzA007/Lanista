class_name TacticsSlot
extends Button

## A 3x3 battlefield slot. It is both a drag source for starters and a drop
## target for other starters or bench fighters.

var camp_screen
var slot_id: String = ""


func _get_drag_data(_at_position: Vector2):
	if camp_screen == null:
		return null
	var fighter_id: String = camp_screen.get_slot_fighter(slot_id)
	if fighter_id.is_empty():
		return null
	set_drag_preview(camp_screen.make_drag_preview(fighter_id, slot_id))
	return {
		"kind": "fighter",
		"fighter_id": fighter_id,
		"origin": "slot",
		"slot": slot_id,
	}


func _can_drop_data(_at_position: Vector2, data) -> bool:
	if camp_screen == null or not data is Dictionary:
		return false
	var valid: bool = camp_screen.can_drop_to_slot(data, slot_id)
	self_modulate = Color(0.55, 1.0, 0.55, 1.0) if valid else Color(1.0, 0.45, 0.4, 1.0)
	return valid


func _drop_data(_at_position: Vector2, data) -> void:
	self_modulate = Color(1, 1, 1, 1)
	if camp_screen != null:
		camp_screen.on_tactics_drop(data, slot_id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		self_modulate = Color(1, 1, 1, 1)
