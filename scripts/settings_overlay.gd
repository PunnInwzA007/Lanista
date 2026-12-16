extends Window
## Shared settings overlay for the title and camp screens.

const UI := preload("res://scripts/ui_kit.gd")
const Settings := preload("res://scripts/game_settings.gd")

var _options := {}
var _status: Label


func _ready() -> void:
	name = "SettingsOverlay"
	title = "Settings"
	exclusive = true
	transient = true
	unresizable = true
	close_requested.connect(queue_free)
	var panel := UI.panel(UI.PANEL, UI.BORDER, 0)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var padding := UI.padding(20, 16)
	panel.add_child(padding)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	padding.add_child(column)
	_add_option(column, "Display Mode", "display_mode", {"windowed": "Windowed", "fullscreen": "Fullscreen"})
	var resolutions := {}
	for id in Settings.RESOLUTIONS:
		resolutions[id] = id.replace("x", " × ")
	_add_option(column, "Window Resolution", "resolution", resolutions)
	_add_option(column, "Combat Simulation Speed", "combat_speed", {"normal": "Normal", "fast": "Fast", "instant": "Instant"})
	column.add_child(UI.divider())
	column.add_child(UI.label("SAVE FOLDER", 11, UI.GOLD))
	var path := UI.label(ProjectSettings.globalize_path("user://saves"), 11, UI.TEXT)
	path.name = "SavesPath"
	path.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	path.tooltip_text = path.text
	column.add_child(path)
	_add_button(column, "OPEN SAVES FOLDER", _open_folder)
	_status = UI.label("", 11, UI.WARNING)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	column.add_child(actions)
	_add_button(actions, "RESET SETTINGS TO DEFAULT", _commit.bind(Settings.DEFAULTS))
	_add_button(actions, "CLOSE", queue_free)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _add_option(parent: VBoxContainer, label: String, key: String, choices: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var caption := UI.label(label, 12, UI.TEXT)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(caption)
	var picker := OptionButton.new()
	picker.name = key
	picker.custom_minimum_size.x = 175
	UI.style_header_action(picker)
	row.add_child(picker)
	for value in choices:
		picker.add_item(choices[value])
		picker.set_item_metadata(picker.item_count - 1, value)
	picker.item_selected.connect(_on_option.bind(key))
	_options[key] = picker


func _add_button(parent: Container, label: String, action: Callable) -> void:
	var button := Button.new()
	button.text = label
	UI.style_header_action(button)
	button.pressed.connect(action)
	parent.add_child(button)


func _on_option(index: int, key: String) -> void:
	var values := GameState.settings.values.duplicate()
	values[key] = _options[key].get_item_metadata(index)
	_commit(values)


func _commit(values: Dictionary) -> void:
	var result := GameState.update_settings(values)
	_status.text = "" if result == OK else "Settings could not be saved. Please try again."
	_refresh()


func _refresh() -> void:
	var values := GameState.settings.values
	for key in _options:
		var picker: OptionButton = _options[key]
		for index in picker.item_count:
			if picker.get_item_metadata(index) == values[key]:
				picker.select(index)
				break
	_options["resolution"].disabled = values["display_mode"] != "windowed"


func _open_folder() -> void:
	var path := ProjectSettings.globalize_path("user://saves")
	if DirAccess.make_dir_recursive_absolute(path) != OK or OS.shell_open(path) != OK:
		_status.text = "Could not open the saves folder."
