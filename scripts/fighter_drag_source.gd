class_name FighterDragSource
extends Button

## Draggable roster/bench fighter. The owning camp screen supplies the preview
## and all mutation logic so this stays a thin UI adapter.

var camp_screen
var fighter_id: String = ""
var origin: String = "roster"
var source_slot: String = ""


func _get_drag_data(_at_position: Vector2):
	if camp_screen == null or fighter_id.is_empty():
		return null
	var data := {
		"kind": "fighter",
		"fighter_id": fighter_id,
		"origin": origin,
		"slot": source_slot,
	}
	if not source_slot.is_empty():
		set_drag_preview(camp_screen.make_drag_preview(fighter_id, source_slot))
	else:
		set_drag_preview(camp_screen.make_drag_preview(fighter_id))
	return data
