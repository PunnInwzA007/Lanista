extends Window
## Read-only view of the campaign's rival roster and its opening formation.

const UI := preload("res://scripts/ui_kit.gd")
const Houses := preload("res://scripts/rival_houses.gd")
const RegionsData := preload("res://data/regions.gd")

var _house: Dictionary
var _fallen: Array


func _init(house: Dictionary, fallen: Array = []) -> void:
	_house = house
	_fallen = fallen
	name = "RivalInspector"
	title = house["name"]
	transient = true
	exclusive = true
	unresizable = true
	visible = false


func _ready() -> void:
	close_requested.connect(queue_free)
	var panel := UI.panel(UI.PANEL, UI.BORDER, 0)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var padding := UI.padding(18, 14)
	panel.add_child(padding)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	padding.add_child(column)
	var heading := _wrapped_label(_house["name"], 20, Color(_house["color"]))
	column.add_child(heading)
	column.add_child(_wrapped_label("%s  ·  %s  ·  Current squad" % [
		_house["home"], RegionsData.region_name(_house["region"]),
	], 11, UI.MUTED))

	var scroll := ScrollContainer.new()
	scroll.name = "InspectorScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	var content := HBoxContainer.new()
	content.name = "InspectorContent"
	content.add_theme_constant_override("separation", 12)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	content.add_child(_build_squad())
	content.add_child(_build_formation())

	var close := Button.new()
	close.text = "CLOSE"
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	UI.style_header_action(close)
	close.pressed.connect(queue_free)
	column.add_child(close)
	close.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _build_squad() -> Control:
	var box := VBoxContainer.new()
	box.name = "RivalSquad"
	box.add_theme_constant_override("separation", 4)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var roster: Array = _house["roster"]
	for index in roster.size():
		if index == 0:
			box.add_child(UI.label("STARTERS", 12, UI.GOLD))
		elif index == Houses.STARTER_COUNT:
			box.add_child(UI.label("RESERVES", 12, UI.GOLD))
		var fighter := Houses.make_fighter(roster[index], roster[index]["id"])
		var panel := UI.panel(UI.CARD, UI.BORDER, 5)
		panel.set_meta("fighter_id", fighter.id)
		panel.tooltip_text = fighter.role_affinity_text()
		var padding := UI.padding(8, 4)
		panel.add_child(padding)
		var details := VBoxContainer.new()
		details.add_theme_constant_override("separation", 2)
		padding.add_child(details)
		details.add_child(_wrapped_label("%s  ·  %s overall" % [fighter.name, fighter.star_text()], 12, UI.TEXT))
		details.add_child(_wrapped_label("%s  ·  %s  ·  %d/5 affinity" % [
			fighter.role, fighter.combat_role(), fighter.role_affinity_for(fighter.combat_role()),
		], 10, UI.GOLD))
		var stats := PackedStringArray()
		for stat in Gladiator.STAT_KEYS:
			stats.append("%s %d" % [stat.to_upper(), fighter.get_stat(stat)])
		details.add_child(_wrapped_label("  ".join(stats), 10, UI.TEXT))
		details.add_child(_wrapped_label("Available  ·  %d fatigue  ·  No injuries" % fighter.fatigue, 10, UI.MUTED))
		box.add_child(panel)
	if not _fallen.is_empty():
		box.add_child(UI.label("FALLEN IN THE ARENA", 12, UI.WARNING))
		for entry in _fallen:
			box.add_child(_wrapped_label("%s  ·  Deceased on day %d" % [entry["name"], entry["day"]], 11, UI.MUTED))
	return box


func _build_formation() -> Control:
	var box := VBoxContainer.new()
	box.name = "RivalFormation"
	box.add_theme_constant_override("separation", 6)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(UI.label("OPENING FORMATION", 12, UI.GOLD))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	box.add_child(grid)
	grid.add_child(Control.new())
	for lane in TacticalRoles.LANES:
		var label := UI.label(TacticalRoles.LANE_LABELS[lane].to_upper(), 10, UI.MUTED)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(label)
	var positions := {}
	var roster: Array = _house["roster"]
	for index in Houses.STARTER_COUNT:
		var fighter: Dictionary = roster[index]
		positions[fighter["tactical_slot"]] = fighter
	for row in TacticalRoles.ROWS:
		var label := UI.label(TacticalRoles.ROW_LABELS[row], 10, UI.MUTED)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		grid.add_child(label)
		for lane in TacticalRoles.LANES:
			var slot: String = "%s_%s" % [row, lane]
			grid.add_child(_formation_cell(slot, positions.get(slot, {})))
	return box


func _formation_cell(slot: String, fighter: Dictionary) -> Control:
	var occupied := not fighter.is_empty()
	var panel := UI.panel(UI.CARD if occupied else UI.CARD_INNER, UI.BORDER, 5)
	panel.custom_minimum_size.y = 48
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.set_meta("tactical_slot", slot)
	var padding := UI.padding(5, 5)
	panel.add_child(padding)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	padding.add_child(box)
	var label := _wrapped_label("%s %s" % [fighter["first_name"], fighter["last_name"]] if occupied else "—", 10, UI.TEXT if occupied else UI.DIM)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	if occupied:
		panel.set_meta("fighter_id", fighter["id"])
		var role := _wrapped_label(fighter["tactical_role"], 10, UI.GOLD)
		role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(role)
	return panel


func _wrapped_label(value: String, font_size: int, color: Color) -> Label:
	var label := UI.label(value, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
