extends Control

const UI := preload("res://scripts/ui_kit.gd")
const RegionsData := preload("res://data/regions.gd")
const CampManagerScript := preload("res://scripts/camp_manager.gd")
const Tips := preload("res://scripts/tooltips.gd")
const FacilitiesData := preload("res://scripts/facilities.gd")
const HousesData := preload("res://scripts/rival_houses.gd")

const MATCH_SCENE := "res://scenes/match_3col.tscn"
const SLOT_NAMES := ["FRONT", "FRONT", "MID", "BACK"]

var _camp
var _selected_id: String = ""
var _region_buttons: Dictionary = {}
var _roster_list: VBoxContainer
var _detail_body: VBoxContainer
var _lineup_list: VBoxContainer
var _tournament_box: VBoxContainer
var _log_label: RichTextLabel
var _memorial_box: VBoxContainer
var _scout_list: VBoxContainer
var _scout_status: Label
var _scout_button: Button
var _region_label: Label
var _status_label: Label
var _gold_label: Label
var _rep_label: Label
var _day_label: Label
var _record_label: Label
var _circuit_label: Label
var _roster_count_label: Label
var _upkeep_label: Label
var _upgrade_popup: PopupPanel
var _calendar_popup: PopupPanel
var _handbook_popup: PopupPanel
var _circuit_popup: PopupPanel
var _facilities_popup: PopupPanel
var _calendar_detail: VBoxContainer


func _ready() -> void:
	_camp = GameState.camp
	if _camp == null:
		_build_fatal("Camp state is unavailable.")
		return
	var roster: Array = _camp.get_roster()
	if not roster.is_empty():
		_selected_id = str(roster[0].id)
	_build_ui()
	_camp.state_changed.connect(_refresh_all)
	_refresh_all()
	if not _camp.last_match_summary.is_empty():
		var last: Dictionary = _camp.last_match_summary
		_set_status(str(last.get("message", "Returned to camp.")), "success" if bool(last.get("won", false)) else "warning")
	else:
		_set_status("Train, sign, and enter the Bronze Pit with four available fighters.")


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = UI.BG
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)

	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	margin.add_child(page)
	page.add_child(_build_header())
	page.add_child(_build_resource_bar())

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 10)
	columns.add_child(_build_roster_column())
	columns.add_child(_build_camp_column())
	columns.add_child(_build_scout_column())
	page.add_child(columns)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	_status_label = UI.label("", 11, UI.MUTED)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_status_label)
	footer.add_child(UI.label("%s  /  LANISTA" % str(_camp.house_name).to_upper(), 9, UI.DIM))
	page.add_child(footer)


func _build_header() -> Control:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	var brand := VBoxContainer.new()
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.add_theme_constant_override("separation", 0)
	brand.add_child(UI.label(str(_camp.house_name).to_upper(), 24, UI.GOLD))
	brand.add_child(UI.label("LANISTA  /  LUDUS MANAGEMENT  /  CAMP & SCOUTING", 9, UI.MUTED))
	header.add_child(brand)
	var handbook := Button.new()
	handbook.text = "HANDBOOK"
	handbook.tooltip_text = "How the camp, calendar, combat, EXP, injuries, and surrender flow work."
	handbook.custom_minimum_size = Vector2(110, 28)
	handbook.focus_mode = Control.FOCUS_ALL
	handbook.pressed.connect(_open_handbook_popup)
	UI.style_secondary_button(handbook)
	header.add_child(handbook)
	var circuit_button := Button.new()
	circuit_button.text = "CIRCUIT"
	circuit_button.tooltip_text = "Arena circuit standings, rival houses, and your season record."
	circuit_button.custom_minimum_size = Vector2(92, 28)
	circuit_button.focus_mode = Control.FOCUS_ALL
	circuit_button.pressed.connect(_open_circuit_popup)
	UI.style_secondary_button(circuit_button)
	header.add_child(circuit_button)
	var facilities_button := Button.new()
	facilities_button.text = "FACILITIES"
	facilities_button.tooltip_text = "Upgrade the training yard, infirmary, scout hall, and market contacts."
	facilities_button.custom_minimum_size = Vector2(104, 28)
	facilities_button.focus_mode = Control.FOCUS_ALL
	facilities_button.pressed.connect(_open_facilities_popup)
	UI.style_secondary_button(facilities_button)
	header.add_child(facilities_button)
	_roster_count_label = UI.label("4 FIGHTERS", 11, UI.MUTED)
	_roster_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_roster_count_label)
	return header


func _build_resource_bar() -> Control:
	var bar := UI.panel(UI.CARD, UI.BORDER, 8)
	var padding := UI.padding(14, 7)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	_row_metric(row, "TREASURY", "_gold_label", UI.GOLD)
	_row_metric(row, "REPUTATION", "_rep_label", UI.TEXT)
	_row_metric(row, "DATE", "_day_label", UI.TEXT)
	_row_metric(row, "CIRCUIT", "_circuit_label", UI.SUCCESS)
	_row_metric(row, "BRACKETS WON", "_record_label", UI.SUCCESS)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var upkeep := UI.label("No daily upkeep", 10, UI.MUTED)
	_upkeep_label = upkeep
	row.add_child(upkeep)
	padding.add_child(row)
	bar.add_child(padding)
	return bar


func _row_metric(parent: HBoxContainer, label_text: String, variable_name: String, color: Color) -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	box.add_child(UI.label(label_text, 9, UI.MUTED))
	var value := UI.label("—", 13, color)
	match variable_name:
		"_gold_label": _gold_label = value
		"_rep_label": _rep_label = value
		"_day_label": _day_label = value
		"_circuit_label": _circuit_label = value
		"_record_label": _record_label = value
	box.add_child(value)
	parent.add_child(box)


func _build_roster_column() -> Control:
	var panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	panel.custom_minimum_size = Vector2(280, 0)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var padding := UI.padding(12, 10)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 7)
	padding.add_child(body)
	panel.add_child(padding)

	var header := HBoxContainer.new()
	header.add_child(UI.label("ROSTER", 12, UI.GOLD))
	var hint := UI.label("select a fighter to train or deploy", 9, UI.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(hint)
	body.add_child(header)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 165)
	UI.style_scrollbar(scroll.get_v_scroll_bar())
	_roster_list = VBoxContainer.new()
	_roster_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roster_list.add_theme_constant_override("separation", 5)
	scroll.add_child(_roster_list)
	body.add_child(scroll)

	var detail_panel := UI.panel(UI.CARD_INNER, UI.BORDER, 8)
	_detail_body = VBoxContainer.new()
	_detail_body.add_theme_constant_override("separation", 4)
	var detail_pad := UI.padding(10, 8)
	detail_pad.add_child(_detail_body)
	detail_panel.add_child(detail_pad)
	body.add_child(detail_panel)
	return panel


func _build_camp_column() -> Control:
	var panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	panel.custom_minimum_size = Vector2(310, 0)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var padding := UI.padding(12, 10)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 7)
	padding.add_child(body)
	panel.add_child(padding)
	body.add_child(UI.label("LINEUP & BRACKET", 12, UI.GOLD))

	_lineup_list = VBoxContainer.new()
	_lineup_list.add_theme_constant_override("separation", 4)
	body.add_child(_lineup_list)

	var lineup_buttons := HBoxContainer.new()
	lineup_buttons.add_theme_constant_override("separation", 8)
	var advance := Button.new()
	advance.text = "ADVANCE DAY"
	advance.tooltip_text = "Advance to the next day. No daily upkeep is charged; scout reports expire and unplayed scheduled offers are marked missed."
	advance.custom_minimum_size = Vector2(140, 30)
	advance.focus_mode = Control.FOCUS_ALL
	advance.pressed.connect(_on_advance_day)
	UI.style_secondary_button(advance)
	lineup_buttons.add_child(advance)
	var calendar_button := Button.new()
	calendar_button.text = "CALENDAR"
	calendar_button.tooltip_text = "Open the monthly calendar, inspect dates, enter a scheduled bout, or advance the day."
	calendar_button.custom_minimum_size = Vector2(110, 30)
	calendar_button.focus_mode = Control.FOCUS_ALL
	calendar_button.pressed.connect(_open_calendar_popup)
	UI.style_secondary_button(calendar_button)
	lineup_buttons.add_child(calendar_button)
	var upkeep_label := UI.label("No daily upkeep. Advance for downtime.", 9, UI.MUTED)
	upkeep_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lineup_buttons.add_child(upkeep_label)
	body.add_child(lineup_buttons)

	body.add_child(UI.divider())
	_tournament_box = VBoxContainer.new()
	_tournament_box.add_theme_constant_override("separation", 5)
	body.add_child(_tournament_box)

	body.add_child(UI.divider())
	body.add_child(UI.label("CAMP LOG", 10, UI.MUTED))
	var log_panel := UI.panel(UI.CARD_INNER, UI.BORDER, 6)
	_log_label = RichTextLabel.new()
	_log_label.bbcode_enabled = true
	_log_label.fit_content = false
	_log_label.scroll_following = true
	_log_label.custom_minimum_size = Vector2(0, 70)
	_log_label.add_theme_font_size_override("normal_font_size", 10)
	_log_label.add_theme_color_override("default_color", UI.MUTED)
	var log_pad := UI.padding(8, 5)
	log_pad.add_child(_log_label)
	log_panel.add_child(log_pad)
	body.add_child(log_panel)

	body.add_child(UI.label("MEMORIAL", 10, UI.MUTED))
	_memorial_box = VBoxContainer.new()
	_memorial_box.add_theme_constant_override("separation", 2)
	body.add_child(_memorial_box)
	return panel


func _build_scout_column() -> Control:
	var panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	panel.custom_minimum_size = Vector2(300, 0)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var padding := UI.padding(12, 10)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 7)
	padding.add_child(body)
	panel.add_child(padding)

	var header := HBoxContainer.new()
	header.add_child(UI.label("SCOUTING", 12, UI.GOLD))
	_region_label = UI.label("Rome", 10, UI.MUTED)
	_region_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_region_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_region_label)
	body.add_child(header)

	var region_grid := GridContainer.new()
	region_grid.columns = 3
	region_grid.add_theme_constant_override("h_separation", 6)
	region_grid.add_theme_constant_override("v_separation", 6)
	var group := ButtonGroup.new()
	group.allow_unpress = false
	for region_id in RegionsData.REGION_ORDER:
		var button := Button.new()
		var region_data := RegionsData.get_region(region_id)
		var perk: Dictionary = region_data.get("perk", {})
		button.text = RegionsData.region_name(region_id)
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(0, 30)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = "%s\nFavored roles: %s\n%s" % [
			str(region_data.get("blurb", "")),
			UI.join_strings(region_data.get("favored_roles", []), " / "),
			str(perk.get("text", "No regional perk.")),
		]
		button.focus_mode = Control.FOCUS_ALL
		UI.style_region_button(button)
		button.pressed.connect(_on_region_pressed.bind(region_id))
		region_grid.add_child(button)
		_region_buttons[region_id] = button
	body.add_child(region_grid)

	_scout_button = Button.new()
	_scout_button.text = "SCOUT ROME"
	_scout_button.custom_minimum_size = Vector2(0, 34)
	_scout_button.focus_mode = Control.FOCUS_ALL
	_scout_button.pressed.connect(_on_scout_pressed)
	UI.style_primary_button(_scout_button)
	body.add_child(_scout_button)

	_scout_status = UI.label("Scout reports last 3 days.", 10, UI.MUTED)
	body.add_child(_scout_status)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UI.style_scrollbar(scroll.get_v_scroll_bar())
	_scout_list = VBoxContainer.new()
	_scout_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scout_list.add_theme_constant_override("separation", 7)
	scroll.add_child(_scout_list)
	body.add_child(scroll)
	return panel


func _refresh_all() -> void:
	if _camp == null or _gold_label == null:
		return
	if _camp.find_gladiator(_selected_id) == null:
		var roster: Array = _camp.get_roster()
		_selected_id = str(roster[0].id) if not roster.is_empty() else ""
	_refresh_resources()
	_refresh_region_buttons()
	_refresh_roster()
	_refresh_detail()
	_refresh_lineup()
	_refresh_tournament()
	_refresh_log()
	_refresh_memorial()
	_refresh_scouts()


func _refresh_resources() -> void:
	_gold_label.text = str(_camp.gold)
	_rep_label.text = str(_camp.reputation)
	_day_label.text = _camp.date_label(_camp.day)
	_circuit_label.text = _camp.circuit_record_text()
	_record_label.text = str(_camp.championships)
	_roster_count_label.text = "%d FIGHTERS" % _camp.get_roster().size()
	_upkeep_label.text = "No daily upkeep"


func _refresh_region_buttons() -> void:
	for region_id in _region_buttons:
		_region_buttons[region_id].set_pressed_no_signal(str(region_id) == _camp.selected_region())
	_region_label.text = RegionsData.region_name(_camp.selected_region())


func _refresh_roster() -> void:
	if _roster_list == null:
		return
	UI.clear_children(_roster_list)
	var roster: Array = _camp.get_roster()
	if roster.is_empty():
		_roster_list.add_child(_empty_state("No fighters.", "Scout a region and sign new blood."))
		return
	var group := ButtonGroup.new()
	group.allow_unpress = false
	for fighter in roster:
		var in_lineup: bool = _camp.lineup.has(str(fighter.id))
		var service := "LINEUP" if in_lineup else "RESERVE"
		if fighter.injury_days > 0:
			service = "INJURED %dD" % fighter.injury_days
		elif fighter.is_fatigue_blocked():
			service = "REST REQUIRED"
		var button := Button.new()
		button.text = "%s, %d\n%s  /  %s  /  %s  /  TOTAL %d  /  %s" % [
			str(fighter.name),
			fighter.age,
			str(fighter.role),
			service,
			fighter.fatigue_badge(),
			fighter.stat_total(),
			fighter.star_text(),
		]
		button.tooltip_text = Tips.fighter(fighter)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(0, 43)
		button.focus_mode = Control.FOCUS_ALL
		button.set_pressed_no_signal(str(fighter.id) == _selected_id)
		button.pressed.connect(_on_select_gladiator.bind(str(fighter.id)))
		UI.style_region_button(button)
		button.add_theme_font_size_override("font_size", 10)
		var state: String = fighter.fatigue_state()
		if state == "Exhausted":
			button.add_theme_color_override("font_color", UI.WARNING)
			button.add_theme_color_override("font_pressed_color", UI.WARNING)
		elif state == "Tired":
			button.add_theme_color_override("font_color", UI.GOLD)
			button.add_theme_color_override("font_pressed_color", UI.GOLD)
		_roster_list.add_child(button)


func _refresh_detail() -> void:
	if _detail_body == null:
		return
	UI.clear_children(_detail_body)
	var fighter = _camp.find_gladiator(_selected_id)
	if fighter == null:
		_detail_body.add_child(UI.label("Select a fighter.", 12, UI.MUTED))
		return
	var header := HBoxContainer.new()
	var name_label := UI.label("%s, %d" % [str(fighter.name), fighter.age], 18, UI.TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name_label)
	var star_tag := UI.label(fighter.star_text(), 10, UI.GOLD)
	star_tag.tooltip_text = "Weighted combat rating from stats, role, traits, scars, wins, and regional lore."
	header.add_child(star_tag)
	var role_tag := UI.label(str(fighter.role).to_upper(), 9, UI.role_color(str(fighter.role)))
	role_tag.tooltip_text = Tips.role(str(fighter.role))
	header.add_child(role_tag)
	if fighter.upgrade_points > 0:
		var upgrade_button := Button.new()
		upgrade_button.text = "UP +%d" % fighter.upgrade_points
		upgrade_button.tooltip_text = "Spend unspent EXP upgrade points manually on any stat."
		upgrade_button.custom_minimum_size = Vector2(54, 24)
		upgrade_button.focus_mode = Control.FOCUS_ALL
		upgrade_button.pressed.connect(_open_upgrade_popup.bind(fighter))
		UI.style_secondary_button(upgrade_button)
		upgrade_button.add_theme_font_size_override("font_size", 8)
		upgrade_button.add_theme_color_override("font_color", UI.GOLD)
		header.add_child(upgrade_button)
	_detail_body.add_child(header)
	_detail_body.add_child(UI.label("%s  /  %s  /  FATIGUE %d (%s)  /  EXP %d/100  /  PTS %d" % [
		RegionsData.region_name(str(fighter.region)),
		"INJURED %dD" % fighter.injury_days if fighter.injury_days > 0 else "READY",
		fighter.fatigue,
		fighter.fatigue_badge(),
		fighter.exp,
		fighter.upgrade_points,
	], 9, UI.MUTED))
	var fatigue_note := UI.label(fighter.fatigue_penalty_text(), 9, UI.WARNING if fighter.fatigue_state() != "Fresh" else UI.SUCCESS)
	fatigue_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_body.add_child(fatigue_note)
	var personal := UI.label(fighter.personal_line() + "  /  " + str(fighter.personal_info.get("quirk", "")), 9, UI.DIM)
	personal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_body.add_child(personal)
	if str(fighter.region) == "rome":
		var perk := UI.label(fighter.region_perk_text(), 9, UI.GOLD)
		perk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail_body.add_child(perk)

	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 4)
	for stat_id in ["str", "agi", "vit", "skl", "mor"]:
		var label := UI.label("%s %d" % [str(stat_id).to_upper(), fighter.get_stat(stat_id)], 10, UI.TEXT)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.tooltip_text = Tips.stat(str(stat_id))
		stats.add_child(label)
	_detail_body.add_child(stats)

	var condition := "Morale %d" % fighter.get_stat("mor")
	if not fighter.injuries.is_empty():
		condition += "  /  INJURIES: " + UI.join_strings(fighter.injuries, ", ")
	_detail_body.add_child(UI.label(condition, 9, UI.MUTED))
	var bond := UI.label(_camp.relationship_text(fighter), 9, UI.MUTED)
	bond.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_body.add_child(bond)

	var history_text := "No history."
	if not fighter.history.is_empty():
		history_text = UI.join_strings(fighter.history.slice(maxi(0, fighter.history.size() - 2), fighter.history.size()), "  ")
	var history := UI.label(history_text, 9, UI.DIM)
	history.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_body.add_child(history)

	var train_label := UI.label("TRAIN  (%d GOLD, +STAT, FATIGUE RISK)" % CampManagerScript.TRAIN_COST, 9, UI.MUTED)
	_detail_body.add_child(train_label)
	var train_grid := GridContainer.new()
	train_grid.columns = 5
	train_grid.add_theme_constant_override("h_separation", 4)
	var train_disabled: bool = not fighter.is_available() or _camp.gold < CampManagerScript.TRAIN_COST
	for stat_id in ["str", "agi", "vit", "skl", "mor"]:
		var train_button := Button.new()
		train_button.text = str(stat_id).to_upper()
		train_button.tooltip_text = Tips.stat(str(stat_id)) + "\n\nTrain for %d gold. Adds fatigue and injury risk." % CampManagerScript.TRAIN_COST
		train_button.custom_minimum_size = Vector2(0, 28)
		train_button.disabled = train_disabled
		train_button.focus_mode = Control.FOCUS_ALL
		train_button.pressed.connect(_on_train.bind(fighter, str(stat_id)))
		UI.style_secondary_button(train_button)
		train_button.add_theme_font_size_override("font_size", 10)
		train_grid.add_child(train_button)
	_detail_body.add_child(train_grid)

	var actions := GridContainer.new()
	actions.columns = 2
	actions.add_theme_constant_override("h_separation", 4)
	actions.add_theme_constant_override("v_separation", 4)
	var lineup_button := Button.new()
	lineup_button.text = "REMOVE FROM LINEUP" if _camp.lineup.has(str(fighter.id)) else "ADD TO LINEUP"
	lineup_button.tooltip_text = Tips.position("FRONT") + "\nLineup order sets Front, Mid, and Back positions."
	lineup_button.custom_minimum_size = Vector2(0, 28)
	lineup_button.focus_mode = Control.FOCUS_ALL
	lineup_button.pressed.connect(_on_toggle_lineup.bind(fighter))
	UI.style_secondary_button(lineup_button)
	lineup_button.add_theme_font_size_override("font_size", 9)
	actions.add_child(lineup_button)
	var rest_button := Button.new()
	rest_button.text = "REST  %dG" % CampManagerScript.REST_COST
	rest_button.custom_minimum_size = Vector2(0, 28)
	rest_button.disabled = _camp.gold < CampManagerScript.REST_COST
	rest_button.focus_mode = Control.FOCUS_ALL
	rest_button.pressed.connect(_on_rest.bind(fighter))
	UI.style_secondary_button(rest_button)
	rest_button.add_theme_font_size_override("font_size", 9)
	actions.add_child(rest_button)
	var sell_button := Button.new()
	sell_button.text = "SELL  %dG" % _camp.sell_value(fighter)
	sell_button.custom_minimum_size = Vector2(0, 28)
	sell_button.focus_mode = Control.FOCUS_ALL
	sell_button.pressed.connect(_on_sell.bind(fighter))
	UI.style_secondary_button(sell_button)
	sell_button.add_theme_font_size_override("font_size", 9)
	sell_button.add_theme_color_override("font_color", UI.WARNING)
	actions.add_child(sell_button)
	var release_button := Button.new()
	release_button.text = "RELEASE"
	release_button.custom_minimum_size = Vector2(0, 28)
	release_button.focus_mode = Control.FOCUS_ALL
	release_button.pressed.connect(_on_release.bind(fighter))
	UI.style_secondary_button(release_button)
	release_button.add_theme_font_size_override("font_size", 9)
	release_button.add_theme_color_override("font_color", UI.WARNING)
	actions.add_child(release_button)
	_detail_body.add_child(actions)


func _refresh_lineup() -> void:
	if _lineup_list == null:
		return
	UI.clear_children(_lineup_list)
	for index in 4:
		var row := UI.panel(UI.CARD_INNER, Color("#302820"), 6, 1)
		var pad := UI.padding(8, 4)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 7)
		var slot := UI.label(SLOT_NAMES[index], 9, UI.DIM)
		slot.custom_minimum_size = Vector2(42, 0)
		hbox.add_child(slot)
		var fighter = null
		if index < _camp.lineup.size():
			fighter = _camp.find_gladiator(str(_camp.lineup[index]))
		if fighter != null:
			row.tooltip_text = Tips.fighter(fighter)
			var condition: String = "  /  " + fighter.fatigue_badge()
			if fighter.injury_days > 0:
				condition = "  /  INJURED %dD  /  %s" % [fighter.injury_days, fighter.fatigue_badge()]
			elif fighter.is_fatigue_blocked():
				condition = "  /  REST REQUIRED  /  %s" % fighter.fatigue_badge()
			var label := UI.label("%s  /  %s%s" % [str(fighter.name), str(fighter.role), condition], 10, UI.TEXT)
			if fighter.fatigue_state() == "Exhausted" or fighter.injury_days > 0:
				label.add_theme_color_override("font_color", UI.WARNING)
			elif fighter.fatigue_state() == "Tired":
				label.add_theme_color_override("font_color", UI.GOLD)
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hbox.add_child(label)
			var up := Button.new()
			up.text = "UP"
			up.tooltip_text = "Move toward the front of the formation."
			up.custom_minimum_size = Vector2(28, 22)
			up.disabled = index == 0
			up.focus_mode = Control.FOCUS_ALL
			up.pressed.connect(_on_move_lineup.bind(index, -1))
			UI.style_region_button(up)
			up.add_theme_font_size_override("font_size", 8)
			hbox.add_child(up)
			var down := Button.new()
			down.text = "DN"
			down.tooltip_text = "Move toward the back of the formation."
			down.custom_minimum_size = Vector2(28, 22)
			down.disabled = index >= _camp.lineup.size() - 1
			down.focus_mode = Control.FOCUS_ALL
			down.pressed.connect(_on_move_lineup.bind(index, 1))
			UI.style_region_button(down)
			down.add_theme_font_size_override("font_size", 8)
			hbox.add_child(down)
			hbox.add_child(UI.label("TOTAL %d  %s" % [fighter.stat_total(), fighter.star_text()], 9, UI.GOLD))
		else:
			var empty := UI.label("EMPTY", 10, UI.MUTED)
			empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hbox.add_child(empty)
		pad.add_child(hbox)
		row.add_child(pad)
		_lineup_list.add_child(row)
	var check: Dictionary = _camp.validate_lineup()
	var status := UI.label(str(check.get("message", "")), 9, UI.SUCCESS if bool(check.get("ok", false)) else UI.WARNING)
	_lineup_list.add_child(status)


func _refresh_tournament() -> void:
	if _tournament_box == null:
		return
	UI.clear_children(_tournament_box)
	if not _camp.tournament.is_empty():
		var tier_index := int(_camp.tournament.get("tier_index", 0))
		var tier: Dictionary = _camp.tier_status(tier_index)
		var round_number := int(_camp.tournament.get("round", 1))
		_tournament_box.add_child(UI.label("%s  /  ROUND %d OF %d" % [
			str(tier.get("name", "Tournament")).to_upper(),
			round_number,
			CampManagerScript.CHAMPION_ROUNDS,
		], 11, UI.GOLD))
		var pending: Dictionary = _camp.pending_match
		if not pending.is_empty():
			var house_color := Color(str(pending.get("house_color", "#d3b16b")))
			_tournament_box.add_child(UI.label("Next: %s  /  Purse %dG" % [
				str(pending.get("enemy_name", "Challengers")),
				int(pending.get("purse", 0)),
			], 10, house_color))
			var arena: Dictionary = pending.get("arena", {})
			if not arena.is_empty():
				var arena_label := UI.label("ARENA: %s" % str(arena.get("name", "Packed Sand")).to_upper(), 8, UI.WARNING)
				arena_label.tooltip_text = str(arena.get("description", ""))
				_tournament_box.add_child(arena_label)
			var enemy: Array = pending.get("enemy", [])
			if not enemy.is_empty():
				var preview_lines: Array[String] = []
				for fighter in enemy:
					preview_lines.append("%s (%s, %.1f★)" % [
						str(fighter.name), str(fighter.role), fighter.star_rating()
					])
				var preview := UI.label("OPPONENT LINEUP  " + UI.join_strings(preview_lines, "   ·   "), 8, UI.MUTED)
				preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				preview.tooltip_text = "Enemy gladiators and their weighted personal star ratings. Scan roles before choosing a tactic."
				_tournament_box.add_child(preview)
			var fight := Button.new()
			fight.text = "FIGHT ROUND %d" % round_number
			fight.custom_minimum_size = Vector2(0, 32)
			fight.focus_mode = Control.FOCUS_ALL
			fight.pressed.connect(_on_fight)
			UI.style_primary_button(fight)
			_tournament_box.add_child(fight)
		else:
			_tournament_box.add_child(UI.label("Four healthy fighters are needed to prepare the next bout.", 9, UI.WARNING))
			var prepare := Button.new()
			prepare.text = "PREPARE NEXT BOUT"
			prepare.custom_minimum_size = Vector2(0, 30)
			prepare.focus_mode = Control.FOCUS_ALL
			prepare.pressed.connect(_on_prepare_match)
			UI.style_secondary_button(prepare)
			_tournament_box.add_child(prepare)
		return

	_tournament_box.add_child(UI.label("CALENDAR  /  %s" % _camp.month_label(_camp.day).to_upper(), 10, UI.MUTED))
	var upcoming: Array = _camp.get_calendar_upcoming(3)
	if upcoming.is_empty():
		_tournament_box.add_child(UI.label("No scheduled arena offers. Advance the day.", 9, UI.DIM))
		return
	for event in upcoming:
		var tier: Dictionary = _camp.tier_status(int(event.get("tier_index", 0)))
		var status := str(event.get("status", "scheduled"))
		var row := UI.panel(UI.CARD_INNER, Color("#302820"), 6, 1)
		var arena: Dictionary = event.get("arena", {})
		row.tooltip_text = "%s — %s vs %s\n%s\nArena: %s — %s\nEntry %dG / Purse %dG / Requires %d reputation.\n%s" % [
			_camp.date_label(int(event.get("day", 0))),
			str(event.get("tier_name", "")),
			str(event.get("house_name", event.get("opponent_name", "Challengers"))),
			str(tier.get("blurb", "")),
			str(arena.get("name", "Packed Sand")),
			str(arena.get("description", "")),
			int(event.get("entry", 0)),
			int(event.get("purse", 0)),
			int(tier.get("min_rep", 0)),
			Tips.calendar(),
		]
		var pad := UI.padding(8, 5)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 5)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		var day_text: String = "TODAY · " + _camp.short_date_label(int(event.get("day", 0))) if int(event.get("day", 0)) == _camp.day else _camp.short_date_label(int(event.get("day", 0)))
		info.add_child(UI.label("%s  /  vs %s" % [day_text, str(event.get("house_name", "Challengers"))], 10, UI.TEXT if status == "scheduled" else UI.DIM))
		info.add_child(UI.label("%s  /  %dG entry  /  %dG purse" % [status.to_upper(), int(event.get("entry", 0)), int(event.get("purse", 0))], 8, UI.MUTED))
		hbox.add_child(info)
		if status == "scheduled":
			var enter := Button.new()
			enter.text = "ENTER" if int(event.get("day", 0)) == _camp.day else _camp.short_date_label(int(event.get("day", 0)))
			enter.custom_minimum_size = Vector2(60, 28)
			enter.tooltip_text = "Enter this scheduled offer. Entry fee %d gold; requires %d reputation and four available fighters." % [
				int(event.get("entry", 0)), int(tier.get("min_rep", 0))
			]
			enter.disabled = int(event.get("day", 0)) != _camp.day or not bool(tier.get("unlocked", false)) or _camp.gold < int(event.get("entry", 0)) or not _camp.tournament.is_empty()
			enter.focus_mode = Control.FOCUS_ALL
			enter.pressed.connect(_on_calendar_enter.bind(str(event.get("id", ""))))
			UI.style_secondary_button(enter)
			enter.add_theme_font_size_override("font_size", 8)
			hbox.add_child(enter)
			var skip := Button.new()
			skip.text = "SKIP"
			skip.custom_minimum_size = Vector2(52, 28)
			skip.tooltip_text = "Decline this arena offer. You can advance the day afterward."
			skip.focus_mode = Control.FOCUS_ALL
			skip.pressed.connect(_on_calendar_skip.bind(str(event.get("id", ""))))
			UI.style_secondary_button(skip)
			skip.add_theme_font_size_override("font_size", 8)
			skip.add_theme_color_override("font_color", UI.WARNING)
			hbox.add_child(skip)
		else:
			hbox.add_child(UI.label(status.to_upper(), 8, UI.MUTED))
		pad.add_child(hbox)
		row.add_child(pad)
		_tournament_box.add_child(row)


func _refresh_log() -> void:
	_log_label.clear()
	for line in _camp.recent_log(6):
		_log_label.append_text("[color=#%s]%s[/color]\n" % [UI.MUTED.to_html(false), str(line)])


func _refresh_memorial() -> void:
	UI.clear_children(_memorial_box)
	if _camp.memorial.is_empty():
		_memorial_box.add_child(UI.label("No fallen yet. The sand is patient.", 9, UI.DIM))
		return
	for record in _camp.memorial.slice(maxi(0, _camp.memorial.size() - 3), _camp.memorial.size()):
		var text := "%s  /  %s  /  %s  /  %s" % [
			str(record.get("name", "")),
			str(record.get("role", "")),
			str(record.get("cause", "")),
			_camp.date_label(int(record.get("day", 0))),
		]
		_memorial_box.add_child(UI.label(text, 9, UI.MUTED))


func _refresh_scouts() -> void:
	if _scout_list == null:
		return
	UI.clear_children(_scout_list)
	var region_name := RegionsData.region_name(_camp.selected_region())
	_scout_button.text = "SCOUT " + region_name.to_upper()
	_scout_status.text = "%d report(s) in camp. Reports last %d days." % [_camp.get_recruits().size(), CampManagerScript.REPORT_DAYS]
	var recruits: Array = _camp.get_recruits()
	if recruits.is_empty():
		_scout_list.add_child(_empty_state("No active reports.", "Choose a region and send scouts. Sign fighters before their reports expire."))
		return
	for fighter in recruits:
		_scout_list.add_child(_make_scout_card(fighter))


func _make_scout_card(fighter) -> Control:
	var card := UI.panel(UI.CARD, UI.BORDER, 7)
	card.tooltip_text = Tips.fighter(fighter)
	var pad := UI.padding(9, 7)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	pad.add_child(box)
	card.add_child(pad)
	var top := HBoxContainer.new()
	var name_label := UI.label("%s, %d" % [str(fighter.name), fighter.age], 14, UI.TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	top.add_child(UI.label(fighter.star_text(), 9, UI.GOLD))
	top.add_child(UI.label(str(fighter.role).to_upper(), 8, UI.role_color(str(fighter.role))))
	box.add_child(top)
	box.add_child(UI.label("%s  /  %s skin  /  %s hair  /  %s" % [
		RegionsData.region_name(str(fighter.region)),
		RegionsData.appearance_label("skin", str(fighter.appearance.get("skin", ""))),
		RegionsData.appearance_label("hair_color", str(fighter.appearance.get("hair_color", ""))),
		RegionsData.appearance_label("hair_style", str(fighter.appearance.get("hair_style", ""))),
	], 8, UI.MUTED))
	var personal := UI.label("%s · %s" % [
		str(fighter.personal_info.get("origin", "Unknown")),
		str(fighter.personal_info.get("background", "Unknown past")),
	], 8, UI.DIM)
	personal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(personal)
	box.add_child(UI.label("STR %d  AGI %d  VIT %d  SKL %d  MOR %d" % [
		fighter.get_stat("str"), fighter.get_stat("agi"), fighter.get_stat("vit"),
		fighter.get_stat("skl"), fighter.get_stat("mor"),
	], 9, UI.TEXT))
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 4)
	var fee_label := UI.label("%dG  /  %dD LEFT" % [
		_camp.sign_fee(fighter),
		_camp.report_days_left(fighter),
	], 9, UI.GOLD)
	fee_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(fee_label)
	var sign_button := Button.new()
	sign_button.text = "SIGN"
	sign_button.tooltip_text = "Sign %s for %d gold. Scout report expires in %d day(s)." % [
		str(fighter.name), _camp.sign_fee(fighter), _camp.report_days_left(fighter)
	]
	sign_button.custom_minimum_size = Vector2(64, 26)
	sign_button.disabled = _camp.gold < _camp.sign_fee(fighter)
	sign_button.focus_mode = Control.FOCUS_ALL
	sign_button.pressed.connect(_on_sign.bind(fighter))
	UI.style_primary_button(sign_button)
	sign_button.add_theme_font_size_override("font_size", 9)
	bottom.add_child(sign_button)
	box.add_child(bottom)
	return card


func _empty_state(title: String, hint: String) -> Control:
	var panel := UI.panel(UI.CARD_INNER, Color("#302820"), 7, 1)
	var pad := UI.padding(12, 14)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	pad.add_child(box)
	panel.add_child(pad)
	box.add_child(UI.label(title, 12, UI.TEXT))
	var hint_label := UI.label(hint, 9, UI.MUTED)
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint_label)
	return panel


func _on_select_gladiator(gladiator_id: String) -> void:
	_selected_id = gladiator_id
	_refresh_roster()
	_refresh_detail()


func _on_region_pressed(region_id: String) -> void:
	if not _camp.select_region(region_id):
		_set_status("That region is unavailable.", "warning")
		return
	_set_status("%s selected. Scout for new prospects." % RegionsData.region_name(region_id))


func _on_scout_pressed() -> void:
	var batch: Array = _camp.scout_region(_camp.selected_region(), 3)
	if batch.is_empty():
		_set_status("The scouts returned empty-handed.", "warning")
		return
	_set_status("Scouts returned with %d prospects from %s." % [batch.size(), RegionsData.region_name(_camp.selected_region())], "success")


func _on_sign(fighter) -> void:
	var result: Dictionary = _camp.sign_recruit(fighter)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")


func _on_train(fighter, stat_id: String) -> void:
	var result: Dictionary = _camp.train(fighter, stat_id)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")


func _on_spend_upgrade_point(fighter, stat_id: String) -> void:
	var result: Dictionary = _camp.spend_upgrade_point(fighter, stat_id)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")
	if _upgrade_popup != null:
		_upgrade_popup.hide()


func _open_upgrade_popup(fighter) -> void:
	if _upgrade_popup != null:
		_upgrade_popup.queue_free()
	_upgrade_popup = PopupPanel.new()
	_upgrade_popup.transparent_bg = false
	add_child(_upgrade_popup)
	var panel := UI.panel(UI.PANEL, UI.BORDER, 10)
	var pad := UI.padding(18, 16)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.add_child(UI.label("SPEND UPGRADE POINT", 13, UI.GOLD))
	box.add_child(UI.label("%s, age %d — %d point(s) available" % [str(fighter.name), fighter.age, fighter.upgrade_points], 10, UI.MUTED))
	for stat_id in ["str", "agi", "vit", "skl", "mor"]:
		var choice := Button.new()
		choice.text = "%s %d  ->  %d" % [str(stat_id).to_upper(), fighter.get_stat(stat_id), fighter.get_stat(stat_id) + 1]
		choice.tooltip_text = Tips.stat(str(stat_id))
		choice.custom_minimum_size = Vector2(300, 32)
		choice.focus_mode = Control.FOCUS_ALL
		choice.pressed.connect(_on_spend_upgrade_point.bind(fighter, str(stat_id)))
		UI.style_secondary_button(choice)
		box.add_child(choice)
	var close := Button.new()
	close.text = "CANCEL"
	close.pressed.connect(_upgrade_popup.hide)
	UI.style_secondary_button(close)
	box.add_child(close)
	pad.add_child(box)
	panel.add_child(pad)
	_upgrade_popup.add_child(panel)
	_upgrade_popup.popup_centered(Vector2i(350, 300))


func _on_rest(fighter) -> void:
	var result: Dictionary = _camp.rest(fighter)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")


func _on_toggle_lineup(fighter) -> void:
	var result: Dictionary = _camp.toggle_lineup(fighter)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")


func _on_move_lineup(index: int, direction: int) -> void:
	var result: Dictionary = _camp.move_lineup(index, direction)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")


func _on_sell(fighter) -> void:
	var result: Dictionary = _camp.sell_gladiator(fighter)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")


func _on_release(fighter) -> void:
	var result: Dictionary = _camp.release_gladiator(fighter)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")


func _on_advance_day() -> void:
	var result: Dictionary = _camp.advance_day()
	var event_text := str(result.get("event", ""))
	var suffix := "" if event_text.is_empty() else "  " + event_text
	var tone := str(result.get("tone", "success"))
	_set_status("Advanced to %s. No daily upkeep.%s" % [_camp.date_label(_camp.day), suffix], tone)


func _open_circuit_popup() -> void:
	if _circuit_popup != null:
		_circuit_popup.queue_free()
	_circuit_popup = PopupPanel.new()
	_circuit_popup.transparent_bg = false
	add_child(_circuit_popup)
	var panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	panel.custom_minimum_size = Vector2(760, 520)
	var pad := UI.padding(22, 16)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	box.add_child(UI.label("ARENA CIRCUIT  /  SEASON STANDINGS", 20, UI.GOLD))
	box.add_child(UI.label("Your record: %s    Rank %d of %d" % [
		_camp.circuit_record_text(),
		_circuit_player_rank(),
		_camp.get_circuit_standings().size(),
	], 10, UI.MUTED))
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	for header_text in ["#", "HOUSE", "PLAYED", "W-L", "PTS", "RIVALRY"]:
		var label := UI.label(header_text, 8, UI.DIM)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL if header_text == "HOUSE" else Control.SIZE_FILL
		label.custom_minimum_size = Vector2(0, 0) if header_text == "HOUSE" else Vector2(62, 0)
		header.add_child(label)
	box.add_child(header)
	for row in _camp.get_circuit_standings():
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		var rank := UI.label("#%d" % int(row.get("rank", 0)), 9, UI.GOLD if bool(row.get("is_player", false)) else UI.MUTED)
		rank.custom_minimum_size = Vector2(30, 0)
		line.add_child(rank)
		var house_name := UI.label(str(row.get("name", "")), 10, Color(str(row.get("color", "#d3b16b"))) if not bool(row.get("is_player", false)) else UI.GOLD)
		house_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not bool(row.get("is_player", false)):
			var house := HousesData.get_house(str(row.get("id", "")))
			house_name.tooltip_text = "%s — %s\n%s" % [
				str(house.get("motto", "")),
				str(house.get("home", "")),
				"Rivalry: %d" % int(row.get("rivalry", 0)),
			]
		line.add_child(house_name)
		var played := UI.label(str(row.get("played", 0)), 9, UI.MUTED)
		played.custom_minimum_size = Vector2(62, 0)
		line.add_child(played)
		var record_text := UI.label("%d-%d" % [int(row.get("wins", 0)), int(row.get("losses", 0))], 9, UI.MUTED)
		record_text.custom_minimum_size = Vector2(62, 0)
		line.add_child(record_text)
		var points := UI.label(str(row.get("points", 0)), 9, UI.TEXT)
		points.custom_minimum_size = Vector2(62, 0)
		line.add_child(points)
		var rivalry := UI.label(str(row.get("rivalry", 0)), 9, UI.WARNING if int(row.get("rivalry", 0)) > 0 else UI.DIM)
		rivalry.custom_minimum_size = Vector2(62, 0)
		line.add_child(rivalry)
		box.add_child(line)
	var next_bout := ""
	if not _camp.tournament.is_empty() and not _camp.pending_match.is_empty():
		next_bout = "Active bracket: Round %d vs %s for %dG purse." % [
			int(_camp.tournament.get("round", 1)),
			str(_camp.pending_match.get("enemy_name", "")),
			int(_camp.pending_match.get("purse", 0)),
		]
	else:
		for event in _camp.get_calendar_upcoming(1):
			next_bout = "Next circuit bout: %s — %s vs %s, %dG purse." % [
				_camp.date_label(int(event.get("day", 0))),
				str(event.get("tier_name", "")),
				str(event.get("house_name", event.get("opponent_name", ""))),
				int(event.get("purse", 0)),
			]
			break
	if not next_bout.is_empty():
		box.add_child(UI.label(next_bout, 9, UI.MUTED))
	var close := Button.new()
	close.text = "CLOSE"
	close.custom_minimum_size = Vector2(100, 32)
	close.pressed.connect(_circuit_popup.hide)
	UI.style_secondary_button(close)
	box.add_child(close)
	pad.add_child(box)
	panel.add_child(pad)
	_circuit_popup.add_child(panel)
	_circuit_popup.popup_centered(Vector2i(800, 520))


func _circuit_player_rank() -> int:
	for row in _camp.get_circuit_standings():
		if bool(row.get("is_player", false)):
			return int(row.get("rank", 1))
	return 1


func _open_facilities_popup() -> void:
	if _facilities_popup != null:
		_facilities_popup.queue_free()
	_facilities_popup = PopupPanel.new()
	_facilities_popup.transparent_bg = false
	add_child(_facilities_popup)
	var panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	panel.custom_minimum_size = Vector2(780, 480)
	var pad := UI.padding(22, 16)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	box.add_child(UI.label("LUDUS FACILITIES", 20, UI.GOLD))
	box.add_child(UI.label("Treasury: %dG  /  Permanent upgrades, no daily upkeep." % _camp.gold, 10, UI.MUTED))
	for facility_id in FacilitiesData.ORDER:
		var def: Dictionary = FacilitiesData.get_def(facility_id)
		var level: int = _camp.facility_level(facility_id)
		var cost: int = _camp.facility_cost(facility_id)
		var row := UI.panel(UI.CARD_INNER, Color("#302820"), 6, 1)
		var row_pad := UI.padding(8, 6)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UI.label("%s  /  LEVEL %d" % [str(def.get("name", facility_id)), level], 11, UI.TEXT))
		var effect := UI.label(str(def.get("effect", "")), 9, UI.MUTED)
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(effect)
		info.add_child(UI.label("Current: " + FacilitiesData.effect_for_level(facility_id, level), 8, UI.GOLD))
		hbox.add_child(info)
		var upgrade := Button.new()
		if level >= FacilitiesData.max_level():
			upgrade.text = "MAX"
			upgrade.disabled = true
		else:
			upgrade.text = "UPGRADE  %dG" % cost
			upgrade.disabled = _camp.gold < cost
			upgrade.pressed.connect(_on_upgrade_facility.bind(facility_id))
		upgrade.custom_minimum_size = Vector2(130, 30)
		upgrade.focus_mode = Control.FOCUS_ALL
		UI.style_secondary_button(upgrade)
		upgrade.add_theme_font_size_override("font_size", 9)
		hbox.add_child(upgrade)
		row_pad.add_child(hbox)
		row.add_child(row_pad)
		box.add_child(row)
	var close := Button.new()
	close.text = "CLOSE"
	close.custom_minimum_size = Vector2(100, 32)
	close.pressed.connect(_facilities_popup.hide)
	UI.style_secondary_button(close)
	box.add_child(close)
	pad.add_child(box)
	panel.add_child(pad)
	_facilities_popup.add_child(panel)
	_facilities_popup.popup_centered(Vector2i(820, 480))


func _on_upgrade_facility(facility_id: String) -> void:
	var result: Dictionary = _camp.upgrade_facility(facility_id)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")
	if bool(result.get("ok", false)):
		_open_facilities_popup()


func _open_handbook_popup() -> void:
	if _handbook_popup != null:
		_handbook_popup.queue_free()
	_handbook_popup = PopupPanel.new()
	_handbook_popup.transparent_bg = false
	add_child(_handbook_popup)
	var panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	panel.custom_minimum_size = Vector2(650, 0)
	var pad := UI.padding(24, 18)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(UI.label("LUDUS HANDBOOK", 22, UI.GOLD))
	var sections := [
		["THE LOOP", "Enter a dated bout from the calendar or active bracket → fight 4v4 → return to camp → train, rest, scout, and sign. Scheduled offers are spaced 4–7 days apart."],
		["COMBAT", "x0 freezes the fight; x1/x2/x5/x10 set speed. The gold gauge is the round clock. Switch tactics mid-match. Surrender triggers a Thumb Up/Down roll weighted by intensity."],
		["ARENA & CROWD", "Every bout has an arena condition. Hits, crits, and kills swing the crowd-favor bar; the favored side gains a small accuracy, crit, and damage edge. Crowd surges are announced in the log."],
		["CIRCUIT", "Eight rival houses contest the arena circuit. Wins earn 3 points and move the standings; repeated bouts build rivalry. The CIRCUIT panel shows the table and your next fixture."],
		["FIGHTERS", "Star rating = role-weighted stats plus lore. Every 100 EXP grants an unspent upgrade point for the stat of your choice. Fatigue is a rotation mechanic: Fresh fighters are clean; Tired and Exhausted fighters lose accuracy, evasion, and damage and face much higher injury risk. At 90+ fatigue, deployment is blocked until rest."],
		["CAMP ECONOMY", "There is no daily upkeep. Gold is spent on signings, training, rest, and tournament entry; purses and downtime events bring it back. Scout reports expire after 3 days."],
		["FACILITIES", "Permanent upgrades improve training gain, injury recovery, scout-report duration, and market fees. Open FACILITIES to spend gold on the ludus itself."],
		["CALENDAR", "The calendar uses real dates starting December 2026. Inspect the month grid, enter today's bout, skip an offer, or advance the day for recovery and training."],
	]
	for section in sections:
		box.add_child(UI.label(str(section[0]), 11, UI.WARNING))
		var body := UI.label(str(section[1]), 9, UI.MUTED)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(600, 0)
		box.add_child(body)
	var close := Button.new()
	close.text = "CLOSE"
	close.custom_minimum_size = Vector2(100, 32)
	close.pressed.connect(_handbook_popup.hide)
	UI.style_secondary_button(close)
	box.add_child(close)
	pad.add_child(box)
	panel.add_child(pad)
	_handbook_popup.add_child(panel)
	_handbook_popup.popup_centered(Vector2i(700, 610))


func _open_calendar_popup() -> void:
	if _calendar_popup != null:
		_calendar_popup.queue_free()
	_calendar_popup = PopupPanel.new()
	_calendar_popup.transparent_bg = false
	add_child(_calendar_popup)
	var panel := UI.panel(UI.PANEL, UI.BORDER, 10)
	panel.custom_minimum_size = Vector2(620, 610)
	var pad := UI.padding(16, 12)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	box.add_child(UI.label("CALENDAR  /  %s" % _camp.month_label(_camp.day).to_upper(), 15, UI.GOLD))
	box.add_child(UI.label("TODAY: %s  /  Inspect any date. Enter only today's scheduled bout, skip ahead, or advance the day." % _camp.date_label(_camp.day), 9, UI.MUTED))

	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	for weekday in ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]:
		var header := UI.label(weekday, 8, UI.DIM)
		header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		header.custom_minimum_size = Vector2(80, 14)
		grid.add_child(header)
	var context: Dictionary = _camp.month_grid(_camp.day)
	for _blank in int(context.get("first_weekday", 0)):
		var empty := Control.new()
		empty.custom_minimum_size = Vector2(80, 48)
		grid.add_child(empty)
	var first_abs_day := int(context.get("first_abs_day", 1))
	var days_count := int(context.get("days", 30))
	for date_number in range(1, days_count + 1):
		var absolute_day := first_abs_day + date_number - 1
		var event: Dictionary = _camp.event_on_day(absolute_day)
		var day_button := Button.new()
		day_button.text = str(date_number)
		if not event.is_empty():
			day_button.text += "\n%dG bout" % int(event.get("purse", 0))
		day_button.tooltip_text = _camp.date_label(absolute_day)
		if not event.is_empty():
			var event_arena: Dictionary = event.get("arena", {})
			day_button.tooltip_text += "\n%s vs %s — %dG purse\nArena: %s" % [
				str(event.get("tier_name", "")),
				str(event.get("house_name", event.get("opponent_name", "Challengers"))),
				int(event.get("purse", 0)),
				str(event_arena.get("name", "Packed Sand")),
			]
		day_button.custom_minimum_size = Vector2(80, 48)
		day_button.focus_mode = Control.FOCUS_ALL
		day_button.clip_text = true
		day_button.pressed.connect(_on_calendar_date_selected.bind(absolute_day))
		UI.style_region_button(day_button)
		day_button.add_theme_font_size_override("font_size", 9)
		if absolute_day == _camp.day:
			day_button.add_theme_color_override("font_color", UI.SUCCESS)
			day_button.add_theme_color_override("font_focus_color", UI.SUCCESS)
		elif not event.is_empty() and str(event.get("status", "")) == "scheduled":
			day_button.add_theme_color_override("font_color", UI.GOLD)
		grid.add_child(day_button)
	box.add_child(grid)

	_calendar_detail = VBoxContainer.new()
	_calendar_detail.add_theme_constant_override("separation", 4)
	box.add_child(_calendar_detail)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	var advance := Button.new()
	advance.text = "ADVANCE DAY"
	advance.custom_minimum_size = Vector2(140, 32)
	advance.focus_mode = Control.FOCUS_ALL
	advance.pressed.connect(_on_calendar_advance_day)
	UI.style_secondary_button(advance)
	bottom.add_child(advance)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	var close := Button.new()
	close.text = "CLOSE"
	close.custom_minimum_size = Vector2(90, 32)
	close.focus_mode = Control.FOCUS_ALL
	close.pressed.connect(_calendar_popup.hide)
	UI.style_secondary_button(close)
	bottom.add_child(close)
	box.add_child(bottom)

	pad.add_child(box)
	panel.add_child(pad)
	_calendar_popup.add_child(panel)
	_calendar_popup.popup_centered(Vector2i(680, 680))
	_on_calendar_date_selected(_camp.day)


func _on_calendar_date_selected(absolute_day: int) -> void:
	if _calendar_detail == null:
		return
	UI.clear_children(_calendar_detail)
	_calendar_detail.add_child(UI.label(_camp.date_label(absolute_day), 12, UI.TEXT))
	var event: Dictionary = _camp.event_on_day(absolute_day)
	if event.is_empty():
		_calendar_detail.add_child(UI.label("No scheduled bout. Advance the day or inspect another date.", 9, UI.MUTED))
		return
	var tier: Dictionary = _camp.tier_status(int(event.get("tier_index", 0)))
	_calendar_detail.add_child(UI.label("%s vs %s  /  %dG purse" % [
		str(event.get("tier_name", "")),
		str(event.get("house_name", event.get("opponent_name", "Challengers"))),
		int(event.get("purse", 0)),
	], 10, UI.GOLD))
	var arena: Dictionary = event.get("arena", {})
	if not arena.is_empty():
		var arena_label := UI.label("ARENA: %s" % str(arena.get("name", "Packed Sand")).to_upper(), 9, UI.WARNING)
		arena_label.tooltip_text = str(arena.get("description", ""))
		_calendar_detail.add_child(arena_label)
	_calendar_detail.add_child(UI.label("%s  /  %dG entry  /  requires %d reputation" % [
		str(event.get("status", "scheduled")).to_upper(),
		int(event.get("entry", 0)),
		int(tier.get("min_rep", 0)),
	], 9, UI.MUTED))
	var status := str(event.get("status", "scheduled"))
	if status == "scheduled":
		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 6)
		if absolute_day == _camp.day:
			var enter := Button.new()
			enter.text = "ENTER BOUT"
			enter.custom_minimum_size = Vector2(120, 28)
			enter.disabled = not bool(tier.get("unlocked", false)) or _camp.gold < int(event.get("entry", 0)) or not _camp.tournament.is_empty()
			enter.pressed.connect(_on_calendar_enter.bind(str(event.get("id", ""))))
			UI.style_primary_button(enter)
			actions.add_child(enter)
		var skip := Button.new()
		skip.text = "SKIP"
		skip.custom_minimum_size = Vector2(70, 28)
		skip.pressed.connect(_on_calendar_skip_from_popup.bind(str(event.get("id", ""))))
		UI.style_secondary_button(skip)
		actions.add_child(skip)
		_calendar_detail.add_child(actions)
	if absolute_day > _camp.day:
		_calendar_detail.add_child(UI.label("Future date — advance days or skip this offer now.", 8, UI.DIM))


func _on_calendar_skip_from_popup(event_id: String) -> void:
	_on_calendar_skip(event_id)
	if _calendar_popup != null:
		_calendar_popup.hide()


func _on_calendar_advance_day() -> void:
	_on_advance_day()
	if _calendar_popup != null:
		_calendar_popup.hide()


func _on_calendar_enter(event_id: String) -> void:
	var result: Dictionary = _camp.accept_calendar_event(event_id)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")
	if bool(result.get("ok", false)):
		get_tree().change_scene_to_file(MATCH_SCENE)


func _on_calendar_skip(event_id: String) -> void:
	var result: Dictionary = _camp.decline_calendar_event(event_id)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")


func _on_fight() -> void:
	if _camp.pending_match.is_empty():
		_set_status("No bout is scheduled.", "warning")
		return
	get_tree().change_scene_to_file(MATCH_SCENE)


func _on_prepare_match() -> void:
	var result: Dictionary = _camp.prepare_pending_match()
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")


func _set_status(message: String, tone: String = "normal") -> void:
	if _status_label == null:
		return
	_status_label.text = message
	match tone:
		"success":
			_status_label.add_theme_color_override("font_color", UI.SUCCESS)
		"warning":
			_status_label.add_theme_color_override("font_color", UI.WARNING)
		_:
			_status_label.add_theme_color_override("font_color", UI.MUTED)


func _build_fatal(message: String) -> void:
	var background := ColorRect.new()
	background.color = UI.BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	var padding := UI.padding(28, 24)
	var box := VBoxContainer.new()
	box.add_child(UI.label("LANISTA", 28, UI.GOLD))
	box.add_child(UI.label(message, 12, UI.WARNING))
	padding.add_child(box)
	panel.add_child(padding)
	center.add_child(panel)
