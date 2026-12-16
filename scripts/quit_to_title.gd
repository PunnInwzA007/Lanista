extends Window

const UI := preload("res://scripts/ui_kit.gd")
const SlotMenu := preload("res://scripts/campaign_slot_menu.gd")

var _status: Label


func _ready() -> void:
	name = "QuitToTitle"
	title = "Return to Main Menu"
	exclusive = true
	transient = true
	unresizable = true
	close_requested.connect(queue_free)
	var panel := UI.panel(UI.PANEL, UI.BORDER, 0)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var padding := UI.padding(18, 14)
	panel.add_child(padding)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	padding.add_child(column)
	var warning := UI.label("Unsaved campaign progress will be lost if you leave without saving.", 13, UI.TEXT)
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(warning)
	_status = UI.label("", 11, UI.WARNING)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	var save := SlotMenu.new()
	save.saving = true
	save.text = "SAVE & QUIT TO MENU"
	save.slot_chosen.connect(_choose_slot)
	UI.style_header_action(save, true)
	column.add_child(save)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	column.add_child(actions)
	var discard := Button.new()
	discard.text = "QUIT WITHOUT SAVING"
	UI.style_header_action(discard)
	discard.pressed.connect(_return_to_title)
	actions.add_child(discard)
	var cancel := Button.new()
	cancel.text = "CANCEL"
	UI.style_header_action(cancel)
	cancel.pressed.connect(queue_free)
	actions.add_child(cancel)
	cancel.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _choose_slot(slot: String) -> void:
	if not GameState.saves.has_slot(slot):
		_save_and_quit(slot)
		return
	var confirmation := ConfirmationDialog.new()
	confirmation.title = "Overwrite campaign"
	confirmation.dialog_text = "Replace the campaign in slot %s before returning to the main menu?" % slot.trim_prefix("slot-")
	confirmation.ok_button_text = "Overwrite"
	confirmation.confirmed.connect(_save_and_quit.bind(slot))
	confirmation.confirmed.connect(confirmation.queue_free)
	confirmation.canceled.connect(confirmation.queue_free)
	add_child(confirmation)
	confirmation.popup_centered()


func _save_and_quit(slot: String) -> void:
	var result := GameState.save_slot(slot)
	if result["ok"]:
		_return_to_title()
	else:
		_status.text = result["message"]


func _return_to_title() -> void:
	if GameState.return_to_title() != OK:
		_status.text = "Could not return to the main menu."
