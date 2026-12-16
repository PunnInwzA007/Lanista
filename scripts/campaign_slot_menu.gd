extends MenuButton
## Camp and title-screen entry points for campaign slots.

signal slot_chosen(slot: String)

const PLAYER_SLOTS := ["slot-1", "slot-2", "slot-3"]

var saving := false
var _slots: Array[String] = []


func _ready() -> void:
	about_to_popup.connect(_refresh_slots)
	get_popup().id_pressed.connect(_choose_slot)


func _refresh_slots() -> void:
	var popup := get_popup()
	popup.clear()
	_slots.clear()
	var existing := {}
	for item in GameState.list_slots():
		existing[item["slot"]] = item
	_slots.assign(PLAYER_SLOTS if saving else existing.keys())
	for index in _slots.size():
		var slot := _slots[index]
		var label := "Slot %s" % slot.trim_prefix("slot-") if slot in PLAYER_SLOTS else slot
		var item: Dictionary = existing.get(slot, {})
		if item.is_empty():
			label += "  —  Empty"
		elif item["ok"]:
			label += "  —  %s · Day %d" % [item["house_name"], item["day"]]
		else:
			label += "  —  Unreadable"
		popup.add_item(label, index)
	if _slots.is_empty():
		popup.add_item("No saved campaigns")
		popup.set_item_disabled(0, true)


func _choose_slot(index: int) -> void:
	if index >= 0 and index < _slots.size():
		slot_chosen.emit(_slots[index])
