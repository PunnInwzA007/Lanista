extends Control

## New-campaign setup. This is the project's entry scene.

const UI := preload("res://scripts/ui_kit.gd")
const CampManagerScript := preload("res://scripts/camp_manager.gd")

const SlotMenu := preload("res://scripts/campaign_slot_menu.gd")

var _house_edit: LineEdit
var _budget_id: String = "standard"
var _tier_id: String = "rookies"
var _budget_buttons: Dictionary = {}
var _tier_buttons: Dictionary = {}
var _preview: Label
var _status: Label


func _ready() -> void:
	_build_ui()
	_select_budget("standard")
	_select_tier("rookies")
	_update_preview()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	column.custom_minimum_size = Vector2(980, 0)
	center.add_child(column)

	var title := UI.label("LANISTA", 46, UI.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var subtitle := UI.label("v%s" % ProjectSettings.get_setting("application/config/version"), 11, UI.MUTED)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(subtitle)
	column.add_child(UI.divider())

	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(content)
	content.add_child(_build_intro_panel())
	content.add_child(_build_setup_panel())

	_status = UI.label("", 10, UI.MUTED)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_status)


func _build_intro_panel() -> Control:
	var panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	panel.custom_minimum_size = Vector2(360, 0)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pad := UI.padding(24, 22)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	pad.add_child(box)
	box.add_child(UI.label("THE LUDUS", 20, UI.GOLD))
	var introduction := UI.label("You are the lanista. Buy the sand, feed the crowd, and turn eight fighters into a house worth fearing.", 11, UI.TEXT)
	introduction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(introduction)
	box.add_child(UI.divider())
	for line in [
		"Eight founding gladiators, four starters and four reserves.",
		"Fatigue, injuries, and scars carry between bouts.",
		"Rival houses, circuit points, crowd favor, and arena conditions.",
		"Training, facilities, scouting, and manual EXP upgrades.",
	]:
		var bullet := UI.label("•  " + line, 10, UI.MUTED)
		bullet.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bullet.custom_minimum_size = Vector2(0, 0)
		box.add_child(bullet)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	box.add_child(UI.label("The mob remembers names.", 11, UI.GOLD))
	panel.add_child(pad)
	return panel


func _build_setup_panel() -> Control:
	var panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	panel.custom_minimum_size = Vector2(590, 0)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pad := UI.padding(24, 18)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	pad.add_child(box)
	box.add_child(UI.label("NEW CAMPAIGN", 20, UI.GOLD))

	box.add_child(UI.label("HOUSE NAME", 9, UI.MUTED))
	_house_edit = LineEdit.new()
	_house_edit.text = "Ludus Aurelius"
	_house_edit.max_length = 32
	_house_edit.placeholder_text = "e.g. Ludus Aurelius"
	_house_edit.custom_minimum_size = Vector2(0, 38)
	_house_edit.add_theme_font_size_override("font_size", 14)
	_house_edit.text_changed.connect(func(_text): _update_preview())
	box.add_child(_house_edit)

	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 10)
	box.add_child(presets)
	var budgets := VBoxContainer.new()
	budgets.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	presets.add_child(budgets)
	budgets.add_child(UI.label("STARTING TREASURY", 9, UI.MUTED))
	var budget_group := ButtonGroup.new()
	for budget_id in ["scavenger", "standard", "patron"]:
		var data: Dictionary = CampManagerScript.BUDGET_PRESETS[budget_id]
		var button := Button.new()
		button.text = "%s  —  %dG" % [data["name"], data["gold"]]
		button.tooltip_text = data["blurb"]
		button.toggle_mode = true
		button.button_group = budget_group
		button.custom_minimum_size = Vector2(0, 32)
		button.focus_mode = Control.FOCUS_ALL
		button.pressed.connect(_select_budget.bind(budget_id))
		UI.style_region_button(button)
		_budget_buttons[budget_id] = button
		budgets.add_child(button)

	var tiers := VBoxContainer.new()
	tiers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	presets.add_child(tiers)
	tiers.add_child(UI.label("STARTING SQUAD", 9, UI.MUTED))
	var tier_group := ButtonGroup.new()
	for tier_id in ["rookies", "seasoned", "veterans"]:
		var data: Dictionary = CampManagerScript.TIER_PRESETS[tier_id]
		var button := Button.new()
		button.text = data["name"]
		button.tooltip_text = data["blurb"]
		button.toggle_mode = true
		button.button_group = tier_group
		button.custom_minimum_size = Vector2(0, 32)
		button.focus_mode = Control.FOCUS_ALL
		button.pressed.connect(_select_tier.bind(tier_id))
		UI.style_region_button(button)
		_tier_buttons[tier_id] = button
		tiers.add_child(button)

	_preview = UI.label("", 9, UI.MUTED)
	_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview.custom_minimum_size = Vector2(0, 44)
	box.add_child(_preview)
	var start := Button.new()
	start.text = "FOUND THE LUDUS"
	start.custom_minimum_size = Vector2(0, 44)
	start.focus_mode = Control.FOCUS_ALL
	start.pressed.connect(_on_start)
	UI.style_primary_button(start)
	box.add_child(start)
	var actions := HBoxContainer.new()
	actions.name = "StartMenuActions"
	actions.add_theme_constant_override("separation", 8)
	box.add_child(actions)
	var load_menu := SlotMenu.new()
	load_menu.name = "LoadCampaign"
	load_menu.text = "LOAD CAMPAIGN"
	load_menu.tooltip_text = "Choose a saved campaign to continue."
	load_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_menu.slot_chosen.connect(_on_load_slot)
	UI.style_header_action(load_menu, true)
	load_menu.custom_minimum_size.y = 36
	actions.add_child(load_menu)
	var settings := Button.new()
	settings.text = "SETTINGS"
	UI.style_header_action(settings)
	settings.custom_minimum_size = Vector2(100, 36)
	settings.pressed.connect(GameState.open_settings.bind(self))
	actions.add_child(settings)
	var quit := Button.new()
	quit.text = "QUIT"
	quit.pressed.connect(func(): get_tree().quit())
	UI.style_header_action(quit)
	quit.custom_minimum_size = Vector2(100, 36)
	actions.add_child(quit)
	panel.add_child(pad)
	return panel


func _select_budget(budget_id: String) -> void:
	if not CampManagerScript.BUDGET_PRESETS.has(budget_id):
		return
	_budget_id = budget_id
	for id in _budget_buttons:
		_budget_buttons[id].set_pressed_no_signal(str(id) == budget_id)
	_update_preview()


func _select_tier(tier_id: String) -> void:
	if not CampManagerScript.TIER_PRESETS.has(tier_id):
		return
	_tier_id = tier_id
	for id in _tier_buttons:
		_tier_buttons[id].set_pressed_no_signal(str(id) == tier_id)
	_update_preview()


func _update_preview() -> void:
	if _preview == null:
		return
	var budget: Dictionary = CampManagerScript.BUDGET_PRESETS[_budget_id]
	var tier: Dictionary = CampManagerScript.TIER_PRESETS[_tier_id]
	var house := _house_edit.text.strip_edges() if _house_edit != null else "Ludus Aurelius"
	if house.is_empty():
		house = "Ludus Aurelius"
	_preview.text = "%s  /  Treasury %dG  /  %s squad  /  8 fighters, 4 starters + 4 reserves  /  No daily upkeep" % [
		house,
		int(budget.get("gold", 0)),
		str(tier.get("name", "Rookie")),
	]


func _on_start() -> void:
	var house := _house_edit.text.strip_edges()
	if house.is_empty():
		_status.text = "Name your ludus before founding it."
		_status.add_theme_color_override("font_color", UI.WARNING)
		return
	_status.text = "Founding %s..." % house
	if not GameState.start_new_campaign(house, _budget_id, _tier_id):
		_status.text = "The initial campaign database is missing or invalid."
		_status.add_theme_color_override("font_color", UI.WARNING)
		return
	get_tree().change_scene_to_file("res://scenes/camp_screen.tscn")


func _on_load_slot(slot: String) -> void:
	var result := GameState.load_slot(slot)
	if result["ok"]:
		get_tree().change_scene_to_file("res://scenes/camp_screen.tscn")
	else:
		_status.text = result["message"]
		_status.add_theme_color_override("font_color", UI.WARNING)
