extends Control

## Phase 1 scouting test bench: region picker, recruit pool, and camp roster.

const RegionsData := preload("res://data/regions.gd")
const ScoutManagerScript := preload("res://scripts/scout_manager.gd")
const GladiatorScript := preload("res://scripts/gladiator.gd")
const UI := preload("res://scripts/ui_kit.gd")

var _manager = ScoutManagerScript.new()
var _region_buttons: Dictionary = {}
var _region_hint: Label
var _scout_button: Button
var _status_label: Label
var _camp_count_label: Label
var _recruit_count_label: Label
var _roster_count_label: Label
var _recruit_list: VBoxContainer
var _roster_list: VBoxContainer
var _recruit_scroll: ScrollContainer


func _ready() -> void:
	_build_ui()
	_manager.recruits_changed.connect(_refresh_recruits)
	_manager.roster_changed.connect(_refresh_roster)
	_region_buttons["rome"].set_pressed_no_signal(true)
	_manager.select_region("rome")
	_update_region_copy()
	_refresh_roster()
	_set_status("Choose a region and scout the provinces for new blood.")


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = UI.BG
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var page_margin := MarginContainer.new()
	page_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page_margin.add_theme_constant_override("margin_left", 24)
	page_margin.add_theme_constant_override("margin_top", 20)
	page_margin.add_theme_constant_override("margin_right", 24)
	page_margin.add_theme_constant_override("margin_bottom", 16)
	add_child(page_margin)

	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	page_margin.add_child(page)
	page.add_child(_build_header())
	page.add_child(UI.divider())
	page.add_child(_build_controls())

	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.custom_minimum_size = Vector2(0, 230)
	content.add_theme_constant_override("separation", 12)
	content.add_child(_build_recruit_panel())
	content.add_child(_build_roster_panel())
	page.add_child(content)
	page.add_child(_build_footer())


func _build_header() -> Control:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)

	var brand := VBoxContainer.new()
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.add_theme_constant_override("separation", 0)
	brand.add_child(UI.label("LANISTA", 34, UI.GOLD))
	brand.add_child(UI.label("LUDUS SCOUTING  /  PHASE 1", 11, UI.MUTED))
	header.add_child(brand)

	var badge := UI.panel(UI.CARD, UI.BORDER, 10)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var padding := UI.padding(14, 7)
	_camp_count_label = UI.label("CAMP  00", 12, UI.GOLD)
	padding.add_child(_camp_count_label)
	badge.add_child(padding)
	header.add_child(badge)
	return header


func _build_controls() -> Control:
	var panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	var padding := UI.padding(16, 12)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 9)
	padding.add_child(body)
	panel.add_child(padding)

	var heading := HBoxContainer.new()
	heading.add_child(UI.label("01  CHOOSE A REGION", 12, UI.GOLD))
	var heading_hint := UI.label("Appearance is locked to the selected province.", 11, UI.MUTED)
	heading_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	heading_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(heading_hint)
	body.add_child(heading)

	var region_row := HBoxContainer.new()
	region_row.add_theme_constant_override("separation", 8)
	var group := ButtonGroup.new()
	group.allow_unpress = false
	for region_id in RegionsData.REGION_ORDER:
		var data := RegionsData.get_region(region_id)
		var button := Button.new()
		button.text = str(data.get("name", region_id.capitalize()))
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(0, 38)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = str(data.get("blurb", ""))
		button.focus_mode = Control.FOCUS_ALL
		UI.style_region_button(button)
		button.pressed.connect(_on_region_pressed.bind(region_id))
		region_row.add_child(button)
		_region_buttons[region_id] = button
	body.add_child(region_row)

	_region_hint = UI.label("", 11, UI.MUTED)
	_region_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_region_hint)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 14)
	_scout_button = Button.new()
	_scout_button.text = "Scout Recruits"
	_scout_button.custom_minimum_size = Vector2(178, 40)
	_scout_button.focus_mode = Control.FOCUS_ALL
	_scout_button.pressed.connect(_on_scout_pressed)
	UI.style_primary_button(_scout_button)
	action_row.add_child(_scout_button)

	var action_hint := UI.label("Scouting replaces the current recruit pool.", 11, UI.MUTED)
	action_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	action_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	action_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action_row.add_child(action_hint)
	body.add_child(action_row)
	return panel


func _build_recruit_panel() -> Control:
	var panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var padding := UI.padding(14, 12)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	padding.add_child(body)
	panel.add_child(padding)

	var header := HBoxContainer.new()
	header.add_child(UI.label("02  AVAILABLE RECRUITS", 12, UI.GOLD))
	_recruit_count_label = UI.label("0 READY", 11, UI.MUTED)
	_recruit_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_recruit_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_recruit_count_label)
	body.add_child(header)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	UI.style_scrollbar(scroll.get_v_scroll_bar())
	body.add_child(scroll)
	_recruit_scroll = scroll

	_recruit_list = VBoxContainer.new()
	_recruit_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recruit_list.add_theme_constant_override("separation", 9)
	scroll.add_child(_recruit_list)
	return panel


func _build_roster_panel() -> Control:
	var panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	panel.custom_minimum_size = Vector2(320, 0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var padding := UI.padding(14, 12)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	padding.add_child(body)
	panel.add_child(padding)

	var header := HBoxContainer.new()
	header.add_child(UI.label("03  CAMP ROSTER", 12, UI.GOLD))
	_roster_count_label = UI.label("0 IN CAMP", 11, UI.MUTED)
	_roster_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_roster_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_roster_count_label)
	body.add_child(header)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	UI.style_scrollbar(scroll.get_v_scroll_bar())
	body.add_child(scroll)

	_roster_list = VBoxContainer.new()
	_roster_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roster_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_roster_list)
	return panel


func _build_footer() -> Control:
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	_status_label = UI.label("Ready.", 11, UI.MUTED)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_status_label)
	footer.add_child(UI.label("LOCAL SESSION", 10, UI.DIM))
	return footer


func _make_recruit_card(gladiator) -> Control:
	var card := UI.panel(UI.CARD, UI.BORDER, 10)
	card.tooltip_text = "History: %s" % UI.join_strings(gladiator.history, "  ")
	var padding := UI.padding(14, 11)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 7)
	padding.add_child(body)
	card.add_child(padding)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	var name_label := UI.label(str(gladiator.name), 20, UI.TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(name_label)
	top.add_child(_make_role_badge(str(gladiator.role)))
	body.add_child(top)

	var meta := UI.label(
		"%s  /  RECRUIT %s" % [
			RegionsData.region_name(str(gladiator.region)).to_upper(),
			str(gladiator.id).to_upper(),
		],
		10,
		UI.MUTED
	)
	body.add_child(meta)

	var appearance_row := HBoxContainer.new()
	appearance_row.add_theme_constant_override("separation", 7)
	appearance_row.add_child(UI.swatch(RegionsData.appearance_color("skin", str(gladiator.appearance.get("skin", "")))))
	appearance_row.add_child(UI.label(RegionsData.appearance_label("skin", str(gladiator.appearance.get("skin", ""))) + " skin", 11, UI.TEXT))
	appearance_row.add_child(UI.label("/", 11, UI.MUTED))
	appearance_row.add_child(UI.swatch(RegionsData.appearance_color("hair_color", str(gladiator.appearance.get("hair_color", "")))))
	appearance_row.add_child(UI.label(RegionsData.appearance_label("hair_color", str(gladiator.appearance.get("hair_color", ""))) + " hair", 11, UI.TEXT))
	appearance_row.add_child(UI.label("/", 11, UI.MUTED))
	appearance_row.add_child(UI.label(RegionsData.appearance_label("hair_style", str(gladiator.appearance.get("hair_style", ""))), 11, UI.TEXT))
	body.add_child(appearance_row)

	var stats_row := HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 6)
	for stat_id in GladiatorScript.STAT_KEYS:
		stats_row.add_child(_make_stat_tile(str(stat_id), gladiator.get_stat(str(stat_id))))
	body.add_child(stats_row)

	var traits_label := UI.label("TRAITS  " + UI.join_strings(gladiator.traits, "  /  "), 11, UI.MUTED)
	traits_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(traits_label)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	var scar_text := "UNSCARRED" if gladiator.scars.is_empty() else "SCARS  " + UI.join_strings(gladiator.scars, "  /  ")
	var scars_label := UI.label(scar_text, 10, UI.MUTED)
	scars_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scars_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scars_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(scars_label)

	var recruit_button := Button.new()
	recruit_button.text = "Recruit"
	recruit_button.custom_minimum_size = Vector2(104, 34)
	recruit_button.tooltip_text = "Add %s to the camp roster" % str(gladiator.name)
	recruit_button.focus_mode = Control.FOCUS_ALL
	recruit_button.pressed.connect(_on_recruit_pressed.bind(gladiator))
	UI.style_secondary_button(recruit_button)
	bottom.add_child(recruit_button)
	body.add_child(bottom)
	return card


func _make_roster_card(gladiator) -> Control:
	var card := UI.panel(UI.CARD, UI.BORDER, 8)
	card.tooltip_text = "Traits: %s" % UI.join_strings(gladiator.traits, ", ")
	var padding := UI.padding(10, 8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	padding.add_child(row)
	card.add_child(padding)

	var stripe := ColorRect.new()
	stripe.color = UI.role_color(str(gladiator.role))
	stripe.custom_minimum_size = Vector2(3, 0)
	stripe.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(stripe)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 1)
	var name_label := UI.label(str(gladiator.name), 15, UI.TEXT)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info.add_child(name_label)
	info.add_child(UI.label("%s  /  %s" % [str(gladiator.role), RegionsData.region_name(str(gladiator.region))], 10, UI.MUTED))
	row.add_child(info)
	row.add_child(UI.label("TOTAL %d" % gladiator.stat_total(), 10, UI.GOLD))
	return card


func _make_role_badge(role_name: String) -> Control:
	var color := UI.role_color(role_name)
	var badge := UI.panel(color.darkened(0.74), color.darkened(0.35), 20, 1)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var padding := UI.padding(10, 4)
	var label := UI.label(role_name.to_upper(), 10, color)
	padding.add_child(label)
	badge.add_child(padding)
	return badge


func _make_stat_tile(stat_id: String, value: int) -> Control:
	var tile := UI.panel(UI.CARD_INNER, Color("#302820"), 6, 1)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var padding := UI.padding(4, 3)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	padding.add_child(box)
	tile.add_child(padding)

	var value_label := UI.label(str(value), 16, UI.TEXT)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(value_label)
	var key_label := UI.label(stat_id.to_upper(), 10, UI.MUTED)
	key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(key_label)
	return tile


func _empty_state(title: String, hint: String) -> Control:
	var panel := UI.panel(UI.CARD_INNER, Color("#302820"), 8, 1)
	var padding := UI.padding(18, 20)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	padding.add_child(box)
	panel.add_child(padding)
	box.add_child(UI.label(title, 14, UI.TEXT))
	var hint_label := UI.label(hint, 11, UI.MUTED)
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint_label)
	return panel


func _refresh_recruits() -> void:
	if _recruit_list == null:
		return
	UI.clear_children(_recruit_list)
	_recruit_count_label.text = "%d READY" % _manager.recruits.size()
	if _manager.recruits.is_empty():
		_recruit_list.add_child(_empty_state("The sand is empty.", "Pick a region above, then scout its provinces to fill the recruit pool."))
		return
	for gladiator in _manager.recruits:
		_recruit_list.add_child(_make_recruit_card(gladiator))


func _refresh_roster() -> void:
	if _roster_list == null:
		return
	UI.clear_children(_roster_list)
	var count: int = _manager.roster.size()
	_camp_count_label.text = "CAMP  %02d" % count
	_roster_count_label.text = "%d IN CAMP" % count
	if count == 0:
		_roster_list.add_child(_empty_state("The camp is quiet.", "Recruit a gladiator to begin building your ludus."))
		return
	for gladiator in _manager.roster:
		_roster_list.add_child(_make_roster_card(gladiator))


func _on_region_pressed(region_id: String) -> void:
	_region_buttons[region_id].set_pressed_no_signal(true)
	if not _manager.select_region(region_id):
		_set_status("That region is unavailable.", "warning")
		return
	_update_region_copy()
	_recruit_scroll.scroll_vertical = 0
	_set_status("%s selected. Scout the province for recruits." % RegionsData.region_name(region_id))


func _on_scout_pressed() -> void:
	var region_name := RegionsData.region_name(str(_manager.selected_region))
	var generated: Array = _manager.scout(ScoutManagerScript.DEFAULT_RECRUIT_COUNT)
	_recruit_scroll.scroll_vertical = 0
	if generated.is_empty():
		_set_status("No recruits answered the call in %s." % region_name, "warning")
		return
	_set_status(
		"Scouted %d recruits from %s. Review them before recruiting." % [generated.size(), region_name],
		"success"
	)


func _on_recruit_pressed(gladiator) -> void:
	var recruit_name := str(gladiator.name)
	if _manager.recruit(gladiator):
		_set_status("%s joins the camp. Roster: %d." % [recruit_name, _manager.roster_size()], "success")
	else:
		_set_status("That recruit is no longer available.", "warning")


func _update_region_copy() -> void:
	var data := RegionsData.get_region(str(_manager.selected_region))
	var roles: Array = data.get("favored_roles", [])
	var traits: Array = data.get("favored_traits", [])
	_region_hint.text = "%s   Favored roles: %s.   Trait lean: %s." % [
		str(data.get("blurb", "")),
		UI.join_strings(roles, " / "),
		UI.join_strings(traits, " / "),
	]
	_scout_button.text = "Scout %s" % str(data.get("name", "Recruits"))


func _set_status(message: String, tone: String = "normal") -> void:
	_status_label.text = message
	match tone:
		"success":
			_status_label.add_theme_color_override("font_color", UI.SUCCESS)
		"warning":
			_status_label.add_theme_color_override("font_color", UI.WARNING)
		_:
			_status_label.add_theme_color_override("font_color", UI.MUTED)
