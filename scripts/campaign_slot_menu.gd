extends MenuButton
## Camp and title-screen entry points for campaign slots.

signal slot_chosen(slot: String)

const UI := preload("res://scripts/ui_kit.gd")
const PLAYER_SLOTS := ["slot-1", "slot-2", "slot-3"]

var saving := false
var _slots: Array[String] = []


func _ready() -> void:
	about_to_popup.connect(_refresh_slots)
	var popup := get_popup()
	popup.id_pressed.connect(_choose_slot)
	var frame := UI.panel_style(UI.PANEL, UI.BORDER, 5)
	frame.content_margin_left = 5
	frame.content_margin_right = 5
	frame.content_margin_top = 5
	frame.content_margin_bottom = 5
	popup.add_theme_stylebox_override("panel", frame)
	popup.add_theme_stylebox_override("hover", UI.panel_style(Color("#392c20"), UI.GOLD, 4))
	popup.add_theme_color_override("font_color", UI.TEXT)
	popup.add_theme_color_override("font_hover_color", UI.GOLD_BRIGHT)
	popup.add_theme_color_override("font_disabled_color", UI.MUTED)
	popup.add_theme_font_size_override("font_size", 12)
	popup.add_theme_constant_override("v_separation", 10)


func _refresh_slots() -> void:
	var popup := get_popup()
	popup.clear()
	if not saving:
		popup.min_size = Vector2i(ceili(size.x), 0)
	_slots.clear()
	var existing := {}
	for item in GameState.list_slots():
		existing[item["slot"]] = item
	if not saving and existing.is_empty():
		popup.add_item("No saved campaigns", 0)
		popup.set_item_disabled(0, true)
		return
	_slots.assign(PLAYER_SLOTS)
	if not saving:
		for slot in existing:
			if slot not in PLAYER_SLOTS:
				_slots.append(slot)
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
		if not saving and not item.get("ok", false):
			popup.set_item_disabled(index, true)
			popup.set_item_tooltip(index, item.get("message", "This slot is empty."))


func _choose_slot(index: int) -> void:
	if index >= 0 and index < _slots.size() and not get_popup().is_item_disabled(index):
		slot_chosen.emit(_slots[index])
