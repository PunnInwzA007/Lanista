extends Control

const UI := preload("res://scripts/ui_kit.gd")
const RegionsData := preload("res://data/regions.gd")
const CampManagerScript := preload("res://scripts/camp_manager.gd")
const Tips := preload("res://scripts/tooltips.gd")
const FacilitiesData := preload("res://scripts/facilities.gd")
const TacticsData := preload("res://scripts/tactics.gd")
const TacticalData := preload("res://scripts/tactical_roles.gd")

const MATCH_SCENE := "res://scenes/match_3col.tscn"

var _camp
var _selected_id: String = ""
var _region_buttons: Dictionary = {}
var _roster_list: VBoxContainer
var _detail_body: VBoxContainer
var _lineup_list: VBoxContainer
var _tournament_box: VBoxContainer
var _log_label: RichTextLabel
var _debrief_box: VBoxContainer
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
var _nav_buttons: Dictionary = {}
var _section_views: Dictionary = {}
var _active_section: String = "home"
var _home_next: Label
var _home_summary: VBoxContainer
var _tactics_grid: GridContainer
var _tactics_roles: VBoxContainer
var _tactics_info: VBoxContainer
var _tactics_roster: VBoxContainer
var _tactics_selected: String = ""
var _training_box: VBoxContainer
var _medical_box: VBoxContainer
var _training_facilities: VBoxContainer
var _transfer_box: VBoxContainer
var _circuit_box: VBoxContainer
var _scout_level_label: Label
var _scout_upgrade_button: Button
var _listing_popup: PopupPanel
var _listing_price: SpinBox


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
		margin.add_theme_constant_override("margin_" + side, 18)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 6)
	add_child(margin)

	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	margin.add_child(page)
	page.add_child(_build_header())
	page.add_child(_build_resource_bar())

	var shell := HBoxContainer.new()
	shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_theme_constant_override("separation", 8)
	page.add_child(shell)
	shell.add_child(_build_sidebar())
	var workspace := VBoxContainer.new()
	workspace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_child(workspace)

	_section_views["home"] = _build_home_section()
	_section_views["squad"] = _build_squad_section()
	_section_views["tactics"] = _build_tactics_section()
	_section_views["training"] = _build_training_section()
	_section_views["scouting"] = _build_scouting_section()
	_section_views["schedule"] = _build_schedule_section()
	_section_views["handbook"] = _build_handbook_section()
	for section_id in _section_views:
		var view: Control = _section_views[section_id]
		view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		view.size_flags_vertical = Control.SIZE_EXPAND_FILL
		view.visible = false
		workspace.add_child(view)
	_section_views["home"].visible = true
	_nav_buttons["home"].set_pressed_no_signal(true)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	_status_label = UI.label("", 11, UI.MUTED)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_status_label)
	footer.add_child(UI.label("%s  /  LANISTA v%s" % [str(_camp.house_name).to_upper(), ProjectSettings.get_setting("application/config/version")], 9, UI.DIM))
	page.add_child(footer)


func _build_sidebar() -> Control:
	var panel := UI.panel(UI.CARD_INNER, UI.BORDER, 10)
	panel.custom_minimum_size = Vector2(186, 0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pad := UI.padding(9, 12)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	pad.add_child(box)
	box.add_child(UI.label("LUDUS", 9, UI.DIM))
	box.add_child(UI.label("NAVIGATION", 11, UI.GOLD))
	box.add_child(UI.divider())
	var group := ButtonGroup.new()
	group.allow_unpress = false
	var sections := [
		["home", "HOME", "Overview, recent feed, and next bout."],
		["squad", "SQUAD", "Roster, profiles, fatigue, EXP, and lineup."],
		["tactics", "TACTICS", "3x3 formation, nine roles, and posture."],
		["training", "TRAINING & MEDICAL", "Drills, rest, injuries, and facilities."],
		["scouting", "SCOUTING & TRANSFERS", "Scout network, prospects, market, and listings."],
		["schedule", "SCHEDULE & CIRCUIT", "Calendar, circuit table, rivalries, briefing."],
		["handbook", "HANDBOOK & MEMORIAL", "Rules and fallen gladiators."],
	]
	for entry in sections:
		var button := Button.new()
		button.text = str(entry[1])
		button.tooltip_text = str(entry[2])
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(0, 38)
		button.focus_mode = Control.FOCUS_ALL
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 10)
		button.pressed.connect(_switch_section.bind(str(entry[0])))
		UI.style_region_button(button)
		_nav_buttons[str(entry[0])] = button
		box.add_child(button)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	box.add_child(UI.label("ZERO DAILY UPKEEP", 8, UI.SUCCESS))
	box.add_child(UI.label("No clipped controls. No hidden costs.", 8, UI.DIM))
	panel.add_child(pad)
	return panel


func _switch_section(section_id: String) -> void:
	if not _section_views.has(section_id):
		return
	_active_section = section_id
	for id in _section_views:
		_section_views[id].visible = str(id) == section_id
	for id in _nav_buttons:
		_nav_buttons[id].set_pressed_no_signal(str(id) == section_id)
	if section_id == "home":
		_refresh_home()
	elif section_id == "squad":
		_refresh_roster()
		_refresh_detail()
		_refresh_lineup()
	elif section_id == "tactics":
		_refresh_tactics()
	elif section_id == "training":
		_refresh_training()
	elif section_id == "scouting":
		_refresh_scouts()
		_refresh_transfers()
	elif section_id == "schedule":
		_refresh_tournament()
		_refresh_circuit_section()
	elif section_id == "handbook":
		_refresh_memorial()


func _build_header() -> Control:
	var header := HBoxContainer.new()
	header.name = "CampHeader"
	header.add_theme_constant_override("separation", 14)
	var brand := VBoxContainer.new()
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.add_theme_constant_override("separation", 0)
	var house_title := UI.label(str(_camp.house_name).to_upper(), 24, UI.GOLD)
	house_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	house_title.tooltip_text = _camp.house_name
	brand.add_child(house_title)
	brand.add_child(UI.label("LANISTA  /  LUDUS MANAGEMENT  /  CAMP & SCOUTING", 9, UI.MUTED))
	header.add_child(brand)

	var actions := HBoxContainer.new()
	actions.name = "CampHeaderActions"
	actions.add_theme_constant_override("separation", 7)
	header.add_child(actions)
	var save_menu := preload("res://scripts/campaign_slot_menu.gd").new()
	save_menu.saving = true
	save_menu.text = "SAVE CAMPAIGN"
	save_menu.tooltip_text = "Choose a campaign save slot."
	save_menu.slot_chosen.connect(_on_save_slot)
	UI.style_header_action(save_menu, true)
	actions.add_child(save_menu)
	var schedule := Button.new()
	schedule.text = "SCHEDULE"
	schedule.tooltip_text = "Open the calendar and circuit workspace."
	schedule.pressed.connect(_switch_section.bind("schedule"))
	UI.style_header_action(schedule)
	actions.add_child(schedule)
	var advance := Button.new()
	advance.text = "ADVANCE DAY"
	advance.tooltip_text = "Advance the calendar. No daily upkeep is charged."
	advance.pressed.connect(_on_advance_day)
	UI.style_header_action(advance)
	actions.add_child(advance)
	var settings := Button.new()
	settings.text = "SETTINGS"
	settings.pressed.connect(GameState.open_settings.bind(self))
	UI.style_header_action(settings)
	actions.add_child(settings)
	var menu := Button.new()
	menu.text = "MAIN MENU"
	menu.pressed.connect(_open_quit_to_title)
	UI.style_header_action(menu)
	actions.add_child(menu)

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


func _build_home_section() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var overview := UI.panel(UI.PANEL, UI.BORDER, 12)
	overview.custom_minimum_size = Vector2(360, 0)
	var pad := UI.padding(18, 16)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.add_child(UI.label("LUDUS OVERVIEW", 18, UI.GOLD))
	box.add_child(UI.label(str(_camp.house_name), 13, UI.TEXT))
	_home_summary = VBoxContainer.new()
	_home_summary.add_theme_constant_override("separation", 5)
	box.add_child(_home_summary)
	box.add_child(UI.divider())
	box.add_child(UI.label("NEXT BOUT", 10, UI.MUTED))
	_home_next = UI.label("No scheduled bout.", 10, UI.TEXT)
	_home_next.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_home_next)
	var quick := HBoxContainer.new()
	quick.add_theme_constant_override("separation", 6)
	var schedule := Button.new()
	schedule.text = "SCHEDULE"
	schedule.custom_minimum_size = Vector2(110, 30)
	schedule.pressed.connect(_switch_section.bind("schedule"))
	UI.style_secondary_button(schedule)
	quick.add_child(schedule)
	var squad := Button.new()
	squad.text = "SQUAD"
	squad.custom_minimum_size = Vector2(90, 30)
	squad.pressed.connect(_switch_section.bind("squad"))
	UI.style_secondary_button(squad)
	quick.add_child(squad)
	box.add_child(quick)
	pad.add_child(box)
	overview.add_child(pad)
	row.add_child(overview)

	var feed := UI.panel(UI.PANEL, UI.BORDER, 12)
	feed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var feed_pad := UI.padding(16, 14)
	var feed_box := VBoxContainer.new()
	feed_box.add_theme_constant_override("separation", 8)
	feed_box.add_child(UI.label("RECENT MATCH / DOWNTIME FEED", 13, UI.GOLD))
	var log_panel := UI.panel(UI.CARD_INNER, UI.BORDER, 6)
	log_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_label = RichTextLabel.new()
	_log_label.bbcode_enabled = true
	_log_label.fit_content = true
	_log_label.scroll_active = false
	_log_label.add_theme_font_size_override("normal_font_size", 10)
	_log_label.add_theme_color_override("default_color", UI.MUTED)
	var feed_scroll := ScrollContainer.new()
	feed_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	feed_scroll.custom_minimum_size.y = 220
	log_panel.add_child(feed_scroll)
	var log_pad := UI.padding(10, 8)
	log_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feed_scroll.add_child(log_pad)
	var entries := VBoxContainer.new()
	entries.add_theme_constant_override("separation", 10)
	log_pad.add_child(entries)
	_debrief_box = VBoxContainer.new()
	entries.add_child(_debrief_box)
	entries.add_child(_log_label)
	feed_box.add_child(log_panel)
	feed_pad.add_child(feed_box)
	feed.add_child(feed_pad)
	row.add_child(feed)
	return row


func _build_squad_section() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var roster_panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	roster_panel.custom_minimum_size = Vector2(300, 0)
	var roster_pad := UI.padding(12, 10)
	var roster_box := VBoxContainer.new()
	roster_box.add_theme_constant_override("separation", 6)
	var roster_head := HBoxContainer.new()
	roster_head.add_child(UI.label("SQUAD", 13, UI.GOLD))
	var count := UI.label("%d fighters" % _camp.get_roster().size(), 9, UI.MUTED)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_head.add_child(count)
	roster_box.add_child(roster_head)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UI.style_scrollbar(scroll.get_v_scroll_bar())
	_roster_list = VBoxContainer.new()
	_roster_list.add_theme_constant_override("separation", 5)
	_roster_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_roster_list)
	roster_box.add_child(scroll)
	roster_pad.add_child(roster_box)
	roster_panel.add_child(roster_pad)
	row.add_child(roster_panel)

	var detail_panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var detail_scroll := ScrollContainer.new()
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UI.style_scrollbar(detail_scroll.get_v_scroll_bar())
	_detail_body = VBoxContainer.new()
	_detail_body.add_theme_constant_override("separation", 5)
	_detail_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.add_child(_detail_body)
	var detail_pad := UI.padding(14, 12)
	detail_pad.add_child(detail_scroll)
	detail_panel.add_child(detail_pad)
	row.add_child(detail_panel)

	var lineup_panel := UI.panel(UI.CARD, UI.BORDER, 12)
	lineup_panel.custom_minimum_size = Vector2(270, 0)
	var lineup_pad := UI.padding(12, 10)
	var lineup_box := VBoxContainer.new()
	lineup_box.add_theme_constant_override("separation", 6)
	lineup_box.add_child(UI.label("STARTING FOUR", 12, UI.GOLD))
	_lineup_list = VBoxContainer.new()
	_lineup_list.add_theme_constant_override("separation", 4)
	lineup_box.add_child(_lineup_list)
	lineup_box.add_child(UI.label("Formation and roles live in Tactics.", 8, UI.DIM))
	var tactics := Button.new()
	tactics.text = "OPEN TACTICS"
	tactics.custom_minimum_size = Vector2(0, 30)
	tactics.pressed.connect(_switch_section.bind("tactics"))
	UI.style_secondary_button(tactics)
	lineup_box.add_child(tactics)
	lineup_pad.add_child(lineup_box)
	lineup_panel.add_child(lineup_pad)
	row.add_child(lineup_panel)
	return row


func _build_tactics_section() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var board_panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	board_panel.custom_minimum_size = Vector2(390, 0)
	var board_pad := UI.padding(14, 12)
	var board_box := VBoxContainer.new()
	board_box.add_theme_constant_override("separation", 7)
	board_box.add_child(UI.label("3x3 BATTLE GRID", 14, UI.GOLD))
	board_box.add_child(UI.label("Drag starters between slots, drag reserves in from the bench, or drop a starter on the bench area to rotate them out.", 9, UI.MUTED))
	_tactics_grid = GridContainer.new()
	_tactics_grid.columns = 3
	_tactics_grid.add_theme_constant_override("h_separation", 5)
	_tactics_grid.add_theme_constant_override("v_separation", 5)
	board_box.add_child(_tactics_grid)
	var bench_drop := TacticsBenchDrop.new()
	bench_drop.camp_screen = self
	bench_drop.custom_minimum_size = Vector2(0, 34)
	bench_drop.add_theme_stylebox_override("panel", UI.panel_style(UI.CARD_INNER, UI.BORDER, 6, 1))
	var bench_label := UI.label("DROP A STARTER HERE TO BENCH", 9, UI.MUTED)
	bench_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bench_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bench_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bench_drop.add_child(bench_label)
	board_box.add_child(bench_drop)
	board_box.add_child(UI.label("BENCH & RESERVES — drag onto the grid", 9, UI.WARNING))
	var roster_scroll := ScrollContainer.new()
	roster_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roster_scroll.custom_minimum_size = Vector2(0, 145)
	roster_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UI.style_scrollbar(roster_scroll.get_v_scroll_bar())
	_tactics_roster = VBoxContainer.new()
	_tactics_roster.add_theme_constant_override("separation", 4)
	_tactics_roster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_scroll.add_child(_tactics_roster)
	board_box.add_child(roster_scroll)
	board_pad.add_child(board_box)
	board_panel.add_child(board_pad)
	row.add_child(board_panel)

	var roles_panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	roles_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var roles_pad := UI.padding(14, 12)
	var roles_box := VBoxContainer.new()
	roles_box.add_theme_constant_override("separation", 5)
	roles_box.add_child(UI.label("ROLE ASSIGNMENT", 14, UI.GOLD))
	_tactics_info = VBoxContainer.new()
	_tactics_info.add_theme_constant_override("separation", 3)
	roles_box.add_child(_tactics_info)
	var roles_scroll := ScrollContainer.new()
	roles_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roles_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roles_scroll.custom_minimum_size = Vector2(0, 180)
	UI.style_scrollbar(roles_scroll.get_v_scroll_bar())
	_tactics_roles = VBoxContainer.new()
	_tactics_roles.add_theme_constant_override("separation", 3)
	roles_scroll.add_child(_tactics_roles)
	roles_box.add_child(roles_scroll)
	roles_pad.add_child(roles_box)
	roles_panel.add_child(roles_pad)
	row.add_child(roles_panel)
	return row


func _build_training_section() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var training_panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	training_panel.custom_minimum_size = Vector2(370, 0)
	var train_pad := UI.padding(14, 12)
	_training_box = VBoxContainer.new()
	_training_box.add_theme_constant_override("separation", 6)
	train_pad.add_child(_training_box)
	training_panel.add_child(train_pad)
	row.add_child(training_panel)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	var medical_panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	var medical_pad := UI.padding(14, 12)
	_medical_box = VBoxContainer.new()
	_medical_box.add_theme_constant_override("separation", 4)
	medical_pad.add_child(_medical_box)
	medical_panel.add_child(medical_pad)
	right.add_child(medical_panel)
	var facility_panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	facility_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var facility_pad := UI.padding(14, 12)
	_training_facilities = VBoxContainer.new()
	_training_facilities.add_theme_constant_override("separation", 5)
	facility_pad.add_child(_training_facilities)
	facility_panel.add_child(facility_pad)
	right.add_child(facility_panel)
	row.add_child(right)
	return row


func _build_scouting_section() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var scout_column := _build_scout_column()
	scout_column.custom_minimum_size = Vector2(420, 0)
	row.add_child(scout_column)
	var transfer_panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	transfer_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var transfer_pad := UI.padding(14, 12)
	var transfer_scroll := ScrollContainer.new()
	transfer_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	transfer_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UI.style_scrollbar(transfer_scroll.get_v_scroll_bar())
	_transfer_box = VBoxContainer.new()
	_transfer_box.add_theme_constant_override("separation", 6)
	_transfer_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	transfer_scroll.add_child(_transfer_box)
	transfer_pad.add_child(transfer_scroll)
	transfer_panel.add_child(transfer_pad)
	row.add_child(transfer_panel)
	return row


func _build_schedule_section() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var schedule := UI.panel(UI.PANEL, UI.BORDER, 12)
	schedule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var schedule_pad := UI.padding(14, 12)
	var schedule_box := VBoxContainer.new()
	schedule_box.add_theme_constant_override("separation", 6)
	schedule_box.add_child(UI.label("SCHEDULE & CIRCUIT", 15, UI.GOLD))
	var quick := HBoxContainer.new()
	quick.add_theme_constant_override("separation", 6)
	var advance := Button.new()
	advance.text = "ADVANCE DAY"
	advance.custom_minimum_size = Vector2(120, 30)
	advance.pressed.connect(_on_advance_day)
	UI.style_secondary_button(advance)
	quick.add_child(advance)
	var calendar := Button.new()
	calendar.text = "MONTH CALENDAR"
	calendar.custom_minimum_size = Vector2(130, 30)
	calendar.pressed.connect(_open_calendar_popup)
	UI.style_secondary_button(calendar)
	quick.add_child(calendar)
	schedule_box.add_child(quick)
	_tournament_box = VBoxContainer.new()
	_tournament_box.add_theme_constant_override("separation", 4)
	schedule_box.add_child(_tournament_box)
	schedule_pad.add_child(schedule_box)
	schedule.add_child(schedule_pad)
	row.add_child(schedule)

	var circuit_panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	circuit_panel.custom_minimum_size = Vector2(430, 0)
	var circuit_pad := UI.padding(14, 12)
	var circuit_scroll := ScrollContainer.new()
	circuit_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	circuit_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UI.style_scrollbar(circuit_scroll.get_v_scroll_bar())
	_circuit_box = VBoxContainer.new()
	_circuit_box.add_theme_constant_override("separation", 4)
	_circuit_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	circuit_scroll.add_child(_circuit_box)
	circuit_pad.add_child(circuit_scroll)
	circuit_panel.add_child(circuit_pad)
	row.add_child(circuit_panel)
	return row


func _build_handbook_section() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var guide := UI.panel(UI.PANEL, UI.BORDER, 12)
	guide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var guide_pad := UI.padding(18, 14)
	guide_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var guide_column := VBoxContainer.new()
	guide_column.add_theme_constant_override("separation", 8)
	guide_pad.add_child(guide_column)
	var factions := Button.new()
	factions.text = "FACTIONS & REGIONS"
	factions.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	factions.pressed.connect(_open_faction_directory)
	UI.style_header_action(factions)
	guide_column.add_child(factions)
	var guide_text := RichTextLabel.new()
	guide_text.bbcode_enabled = true
	guide_text.fit_content = false
	guide_text.scroll_active = true
	guide_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	guide_text.custom_minimum_size = Vector2(0, 260)
	guide_text.add_theme_font_size_override("normal_font_size", 9)
	guide_text.add_theme_font_size_override("bold_font_size", 10)
	guide_text.add_theme_color_override("default_color", UI.MUTED)
	var guide_lines := "[b][color=#%s]LUDUS HANDBOOK[/color][/b]\n" % UI.GOLD.to_html(false)
	for section in _handbook_sections():
		guide_lines += "\n[b][color=#%s]%s[/color][/b]\n%s\n" % [
			UI.WARNING.to_html(false), str(section[0]), str(section[1])
		]
	guide_text.text = guide_lines
	guide_column.add_child(guide_text)
	guide.add_child(guide_pad)
	row.add_child(guide)
	var memorial := UI.panel(UI.PANEL, UI.BORDER, 12)
	memorial.custom_minimum_size = Vector2(350, 0)
	var memorial_pad := UI.padding(16, 14)
	var memorial_box := VBoxContainer.new()
	memorial_box.add_theme_constant_override("separation", 5)
	memorial_box.add_child(UI.label("MEMORIAL", 15, UI.GOLD))
	memorial_box.add_child(UI.label("The fallen are not forgotten.", 9, UI.DIM))
	_memorial_box = VBoxContainer.new()
	_memorial_box.add_theme_constant_override("separation", 3)
	memorial_box.add_child(_memorial_box)
	memorial_pad.add_child(memorial_box)
	memorial.add_child(memorial_pad)
	row.add_child(memorial)
	return row


func _open_faction_directory() -> void:
	var directory := preload("res://scripts/faction_directory.gd").new(_camp.rival_houses, _camp.rival_fallen)
	add_child(directory)
	directory.popup_centered(Vector2i(620, 450))


func _handbook_sections() -> Array:
	return [
		["THE LOOP", "Enter a dated bout from the calendar or active bracket → fight 4v4 → return to camp → train, rest, scout, and sign. Scheduled offers are spaced 4–7 days apart."],
		["COMBAT", "x0 freezes the fight; x1/x2/x5/x10 set speed. The gold gauge is the round clock. Switch tactics mid-match. Surrender triggers a Thumb Up/Down roll weighted by intensity."],
		["ARENA & CROWD", "Every bout has an arena condition. Hits, crits, and kills swing the crowd-favor bar; the favored side gains a small accuracy, crit, and damage edge. Crowd surges are announced in the log."],
		["CIRCUIT", "Eight rival houses contest the arena circuit. Wins earn 3 points and move the standings; repeated bouts build rivalry. The CIRCUIT panel shows the table and your next fixture."],
		["TACTICS", "The 3x3 grid has three depths and three lanes. Lanes affect flanking, reach, and vulnerability. The nine roles each have a clear upside and downside; read their tooltips before deployment."],
		["FIGHTERS", "Star rating = role-weighted stats plus lore. Every 100 EXP grants an unspent upgrade point for the stat of your choice. Fatigue is a rotation mechanic: Fresh fighters are clean; Tired and Exhausted fighters lose accuracy, evasion, and damage and face much higher injury risk. At 90+ fatigue, deployment is blocked until rest."],
		["CAMP ECONOMY", "There is no daily upkeep. Gold is spent on signings, training, rest, tournament entry, scouting levels, and facilities; purses, downtime events, and transfers bring it back."],
		["FACILITIES", "Permanent upgrades improve training gain, injury recovery, scout-report duration, and market fees. Open TRAINING & MEDICAL to spend gold on the ludus itself."],
		["CALENDAR", "The calendar uses real dates starting December 2026. Inspect the month grid, enter today's bout, skip an offer, or advance the day for recovery and training."],
	]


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
	var level_row := HBoxContainer.new()
	level_row.add_theme_constant_override("separation", 6)
	_scout_level_label = UI.label("SCOUT Lv. 1", 10, UI.GOLD)
	_scout_level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_row.add_child(_scout_level_label)
	_scout_upgrade_button = Button.new()
	_scout_upgrade_button.text = "UPGRADE"
	_scout_upgrade_button.custom_minimum_size = Vector2(92, 26)
	_scout_upgrade_button.focus_mode = Control.FOCUS_ALL
	_scout_upgrade_button.pressed.connect(_on_upgrade_scout)
	UI.style_secondary_button(_scout_upgrade_button)
	level_row.add_child(_scout_upgrade_button)
	body.add_child(level_row)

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
	_refresh_home()
	_refresh_tactics()
	_refresh_training()
	_refresh_transfers()
	_refresh_circuit_section()


func _refresh_resources() -> void:
	_gold_label.text = str(_camp.gold)
	_rep_label.text = str(_camp.reputation)
	_day_label.text = _camp.date_label(_camp.day)
	var rank := _circuit_player_rank()
	_circuit_label.text = "#%d  %s" % [rank, _camp.circuit_record_text()]
	_record_label.text = str(_camp.championships)
	_roster_count_label.text = "%d FIGHTERS" % _camp.get_roster().size()
	_upkeep_label.text = "No daily upkeep"


func _refresh_home() -> void:
	if _home_summary == null:
		return
	UI.clear_children(_home_summary)
	var leaders: Array = _camp.get_circuit_standings()
	var rank := _circuit_player_rank()
	for line in [
		"Record: %s" % _camp.circuit_record_text(),
		"Circuit rank: #%d of %d" % [rank, leaders.size()],
		"Treasury: %dG    Reputation: %d" % [_camp.gold, _camp.reputation],
		"Roster: %d fighters    Scout: %s" % [
			_camp.get_roster().size(),
			("Lv. %d" % _camp.scout_level) if _camp.scout_level > 0 else "none",
		],
	]:
		_home_summary.add_child(UI.label(line, 10, UI.TEXT))
	var ready := 0
	var tired := 0
	var exhausted := 0
	for fighter in _camp.get_roster():
		match fighter.fatigue_state():
			"Fresh":
				ready += 1
			"Tired":
				tired += 1
			"Exhausted":
				exhausted += 1
	_home_summary.add_child(UI.label("Condition: %d fresh / %d tired / %d exhausted" % [ready, tired, exhausted], 9, UI.WARNING if tired + exhausted > 0 else UI.SUCCESS))
	if not _home_next == null:
		var next := ""
		if not _camp.pending_match.is_empty():
			next = "Round %d vs %s — %dG purse." % [
				int(_camp.tournament.get("round", 1)),
				str(_camp.pending_match.get("enemy_name", "")),
				int(_camp.pending_match.get("purse", 0)),
			]
		else:
			var upcoming: Array = _camp.get_calendar_upcoming(1)
			if not upcoming.is_empty():
				var event: Dictionary = upcoming[0]
				next = "%s — %s vs %s, %dG purse." % [
					_camp.date_label(int(event.get("day", 0))),
					str(event.get("tier_name", "")),
					str(event.get("house_name", event.get("opponent_name", ""))),
					int(event.get("purse", 0)),
				]
		_home_next.text = next if not next.is_empty() else "No bout scheduled. Advance the calendar."
	_refresh_log()


func _refresh_tactics() -> void:
	if _tactics_grid == null:
		return
	UI.clear_children(_tactics_grid)
	var slots: Array = _camp.get_tactical_slots()
	if _tactics_selected.is_empty():
		for entry in slots:
			if not str(entry.get("fighter_id", "")).is_empty():
				_tactics_selected = str(entry.get("fighter_id", ""))
				break
	for entry in slots:
		var role_id := str(entry.get("role", ""))
		var fighter = entry.get("fighter")
		var slot := str(entry.get("slot", ""))
		var button := TacticsSlot.new()
		button.camp_screen = self
		button.slot_id = slot
		button.text = "%s\n%s %s\n%s" % [
			str(entry.get("name", "—")),
			role_id if not role_id.is_empty() else "EMPTY",
			str(fighter.role_affinity_stars(role_id)) if fighter != null and not role_id.is_empty() else "",
			TacticalData.slot_label(slot),
		]
		button.custom_minimum_size = Vector2(108, 70)
		button.focus_mode = Control.FOCUS_ALL
		button.add_theme_font_size_override("font_size", 8)
		button.tooltip_text = "%s\nDrag a starter or bench fighter here.\n%s" % [
			TacticalData.slot_label(slot),
			role_id if not role_id.is_empty() else "Empty slot",
		]
		button.pressed.connect(_select_tactical_slot.bind(slot))
		UI.style_region_button(button)
		_tactics_grid.add_child(button)

	UI.clear_children(_tactics_info)
	var selected = _camp.find_gladiator(_tactics_selected)
	if selected != null:
		_tactics_info.add_child(UI.label("%s  /  %s %s" % [str(selected.name), selected.combat_role(), selected.role_affinity_stars(selected.combat_role())], 11, UI.TEXT))
		_tactics_info.add_child(UI.label("Class: %s  /  %s  /  %s" % [
			str(selected.role), selected.fatigue_badge(), TacticalData.slot_label(str(selected.tactical_slot))
		], 9, UI.MUTED))
		_tactics_info.add_child(UI.label(TacticalData.role_tooltip(selected.combat_role()), 9, UI.MUTED))
		var clear := Button.new()
		clear.text = "CLEAR SELECTION"
		clear.custom_minimum_size = Vector2(0, 24)
		clear.pressed.connect(func(): _tactics_selected = ""; _refresh_tactics())
		UI.style_secondary_button(clear)
		_tactics_info.add_child(clear)
	else:
		_tactics_info.add_child(UI.label("Select a fighter on the grid.", 10, UI.MUTED))

	UI.clear_children(_tactics_roles)
	var current_role: String = selected.combat_role() if selected != null else ""
	if selected != null:
		var selected_row := TacticalData.slot_row(str(selected.tactical_slot))
		_tactics_roles.add_child(UI.label("ROW LOCKED: %s — only %s roles are valid." % [
			str(TacticalData.ROW_LABELS.get(selected_row, selected_row)).to_upper(),
			str(TacticalData.ROW_LABELS.get(selected_row, selected_row)),
		], 9, UI.WARNING))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		for role_id in TacticalData.roles_for_row(selected_row):
			var role_button := Button.new()
			role_button.text = "%s %s" % [str(role_id), selected.role_affinity_stars(str(role_id))]
			role_button.toggle_mode = true
			role_button.custom_minimum_size = Vector2(0, 27)
			role_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			role_button.add_theme_font_size_override("font_size", 8)
			role_button.tooltip_text = TacticalData.role_tooltip(str(role_id)) + "\nAffinity: %s" % selected.role_affinity_stars(str(role_id))
			role_button.set_pressed_no_signal(str(role_id) == current_role)
			role_button.pressed.connect(_on_tactics_role.bind(str(role_id)))
			UI.style_region_button(role_button)
			row.add_child(role_button)
		_tactics_roles.add_child(row)
	var posture_label := UI.label("POSTURE", 9, UI.MUTED)
	_tactics_roles.add_child(posture_label)
	var posture_row := HBoxContainer.new()
	posture_row.add_theme_constant_override("separation", 3)
	for plan_id in TacticsData.ORDER:
		var plan := TacticsData.get_plan(str(plan_id))
		var plan_button := Button.new()
		plan_button.text = str(plan.get("name", plan_id))
		plan_button.toggle_mode = true
		plan_button.custom_minimum_size = Vector2(0, 26)
		plan_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		plan_button.add_theme_font_size_override("font_size", 8)
		plan_button.tooltip_text = "%s\n%s" % [str(plan.get("summary", "")), str(plan.get("tradeoff", ""))]
		plan_button.set_pressed_no_signal(str(plan_id) == _camp.tactical_posture)
		plan_button.pressed.connect(_on_posture_pressed.bind(str(plan_id)))
		UI.style_region_button(plan_button)
		posture_row.add_child(plan_button)
	_tactics_roles.add_child(posture_row)

	UI.clear_children(_tactics_roster)
	for athlete in _camp.get_roster():
		var source := FighterDragSource.new()
		source.camp_screen = self
		source.fighter_id = str(athlete.id)
		source.origin = "roster"
		source.text = "%s  /  %s %s  /  %s" % [
			str(athlete.name),
			athlete.combat_role(),
			athlete.role_affinity_stars(athlete.combat_role()),
			"LINEUP" if _camp.lineup.has(str(athlete.id)) else "BENCH",
		]
		source.alignment = HORIZONTAL_ALIGNMENT_LEFT
		source.custom_minimum_size = Vector2(0, 30)
		source.add_theme_font_size_override("font_size", 8)
		source.tooltip_text = Tips.fighter(athlete)
		source.disabled = not athlete.is_available() and not _camp.lineup.has(str(athlete.id))
		source.pressed.connect(_select_tactical_fighter.bind(str(athlete.id)))
		UI.style_region_button(source)
		_tactics_roster.add_child(source)


func _refresh_training() -> void:
	if _training_box == null:
		return
	UI.clear_children(_training_box)
	_training_box.add_child(UI.label("TRAINING & DRILLS", 14, UI.GOLD))
	var fighter = _camp.find_gladiator(_selected_id)
	if fighter == null:
		_training_box.add_child(UI.label("Select a fighter in Squad first.", 10, UI.MUTED))
	else:
		_training_box.add_child(UI.label("%s  /  %s  /  %s" % [str(fighter.name), str(fighter.role), fighter.fatigue_badge()], 11, UI.TEXT))
		_training_box.add_child(UI.label(fighter.fatigue_penalty_text(), 9, UI.WARNING if fighter.fatigue_state() != "Fresh" else UI.SUCCESS))
		_training_box.add_child(UI.label("EXP %d/100  /  UNSET PTS %d  /  INJURY %s" % [
			fighter.exp, fighter.upgrade_points, ("%d day(s)" % fighter.injury_days) if fighter.injury_days > 0 else "none"
		], 9, UI.MUTED))
		var drills := HBoxContainer.new()
		drills.add_theme_constant_override("separation", 4)
		for stat_id in ["str", "agi", "vit", "skl", "mor"]:
			var button := Button.new()
			button.text = str(stat_id).to_upper()
			button.custom_minimum_size = Vector2(0, 30)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.tooltip_text = Tips.stat(str(stat_id)) + "\n\nTrain for %d gold. Adds fatigue and injury risk." % CampManagerScript.TRAIN_COST
			button.disabled = not fighter.is_available() or _camp.gold < CampManagerScript.TRAIN_COST
			button.pressed.connect(_on_train.bind(fighter, str(stat_id)))
			UI.style_secondary_button(button)
			drills.add_child(button)
		_training_box.add_child(drills)
		var rest := Button.new()
		rest.text = "REST  —  %dG  /  -55 FATIGUE" % CampManagerScript.REST_COST
		rest.custom_minimum_size = Vector2(0, 30)
		rest.disabled = _camp.gold < CampManagerScript.REST_COST
		rest.pressed.connect(_on_rest.bind(fighter))
		UI.style_secondary_button(rest)
		_training_box.add_child(rest)
		var list_button := Button.new()
		list_button.text = "LIST FOR SALE (CUSTOM PRICE)"
		list_button.custom_minimum_size = Vector2(0, 30)
		list_button.disabled = _camp.lineup.has(str(fighter.id))
		list_button.tooltip_text = "Custom asking price; overpricing lowers buyer interest."
		list_button.pressed.connect(_open_listing_popup.bind(fighter))
		UI.style_secondary_button(list_button)
		_training_box.add_child(list_button)

	UI.clear_children(_medical_box)
	_medical_box.add_child(UI.label("MEDICAL & RECOVERY", 13, UI.GOLD))
	var injured := 0
	for athlete in _camp.get_roster():
		if athlete.injury_days > 0 or athlete.is_fatigue_blocked():
			injured += 1
			var status := "%s — " % str(athlete.name)
			if athlete.injury_days > 0:
				status += "INJURED %dD" % athlete.injury_days
			else:
				status += "REST REQUIRED"
			_medical_box.add_child(UI.label(status + "  /  " + athlete.fatigue_penalty_text(), 9, UI.WARNING if athlete.is_fatigue_blocked() or athlete.injury_days > 0 else UI.MUTED))
	if injured == 0:
		_medical_box.add_child(UI.label("No injured or blocked fighters. Rotation is healthy.", 9, UI.SUCCESS))

	UI.clear_children(_training_facilities)
	_training_facilities.add_child(UI.label("LUDUS FACILITIES", 13, UI.GOLD))
	_training_facilities.add_child(UI.label("Treasury: %dG  /  permanent upgrades." % _camp.gold, 9, UI.MUTED))
	for facility_id in FacilitiesData.ORDER:
		var def: Dictionary = FacilitiesData.get_def(facility_id)
		var level: int = _camp.facility_level(facility_id)
		var cost: int = _camp.facility_cost(facility_id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var info := UI.label("%s Lv.%d — %s" % [str(def.get("name", facility_id)), level, FacilitiesData.effect_for_level(facility_id, level)], 9, UI.MUTED)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(info)
		var button := Button.new()
		button.text = "MAX" if cost < 0 else "UP %dG" % cost
		button.disabled = cost < 0 or _camp.gold < cost
		button.custom_minimum_size = Vector2(86, 26)
		button.pressed.connect(_on_upgrade_facility_inline.bind(facility_id))
		UI.style_secondary_button(button)
		row.add_child(button)
		_training_facilities.add_child(row)


func _refresh_transfers() -> void:
	if _transfer_box == null:
		return
	UI.clear_children(_transfer_box)
	_transfer_box.add_child(UI.label("RIVAL-HOUSE TRANSFER MARKET", 13, UI.GOLD))
	for entry in _camp.get_transfer_market():
		var fighter = entry.get("gladiator")
		if fighter == null:
			continue
		var row := UI.panel(UI.CARD_INNER, UI.BORDER, 5)
		var pad := UI.padding(8, 5)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 5)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UI.label("%s, %d — %s  /  %s" % [str(fighter.name), fighter.age, str(fighter.role), fighter.star_text()], 10, UI.TEXT))
		info.add_child(UI.label("%s  /  %s  /  %dG" % [str(entry.get("house_name", "")), fighter.fatigue_badge(), int(entry.get("price", 0))], 8, UI.MUTED))
		hbox.add_child(info)
		var buy := Button.new()
		buy.text = "BUY %dG" % int(entry.get("price", 0))
		buy.custom_minimum_size = Vector2(90, 28)
		buy.disabled = _camp.gold < int(entry.get("price", 0))
		buy.pressed.connect(_on_buy_market.bind(str(fighter.id)))
		UI.style_secondary_button(buy)
		hbox.add_child(buy)
		pad.add_child(hbox)
		row.add_child(pad)
		_transfer_box.add_child(row)

	_transfer_box.add_child(UI.label("YOUR LISTINGS", 13, UI.GOLD))
	var listings: Dictionary = _camp.get_transfer_listings()
	if listings.is_empty():
		_transfer_box.add_child(UI.label("No fighters listed. Use Squad → fighter profile → LIST FOR SALE.", 9, UI.DIM))
	for fighter_id in listings:
		var fighter = _camp.find_gladiator(str(fighter_id))
		if fighter == null:
			continue
		var entry: Dictionary = listings[fighter_id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var info := UI.label("%s — asking %dG (guide %dG)" % [str(fighter.name), int(entry.get("price", 0)), int(entry.get("market_value", 0))], 9, UI.TEXT)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var withdraw := Button.new()
		withdraw.text = "WITHDRAW"
		withdraw.custom_minimum_size = Vector2(92, 26)
		withdraw.pressed.connect(_on_unlist.bind(str(fighter_id)))
		UI.style_secondary_button(withdraw)
		row.add_child(withdraw)
		_transfer_box.add_child(row)

	_transfer_box.add_child(UI.label("OFFERS", 13, UI.GOLD))
	var offers: Array = _camp.get_transfer_offers()
	if offers.is_empty():
		_transfer_box.add_child(UI.label("No rival offers yet. Fair prices and calendar days attract buyers.", 9, UI.DIM))
	for offer in offers:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		var info := UI.label("%s offers %dG for %s" % [str(offer.get("house_name", "")), int(offer.get("price", 0)), str(offer.get("fighter_name", ""))], 9, UI.TEXT)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var accept := Button.new()
		accept.text = "ACCEPT"
		accept.custom_minimum_size = Vector2(78, 26)
		accept.pressed.connect(_on_accept_offer.bind(str(offer.get("id", ""))))
		UI.style_secondary_button(accept)
		row.add_child(accept)
		var reject := Button.new()
		reject.text = "REJECT"
		reject.custom_minimum_size = Vector2(78, 26)
		reject.pressed.connect(_on_reject_offer.bind(str(offer.get("id", ""))))
		UI.style_secondary_button(reject)
		row.add_child(reject)
		_transfer_box.add_child(row)


func _circuit_house_cell(row: Dictionary) -> Control:
	var house_name := str(row["name"])
	if row["is_player"]:
		var label := UI.label(house_name, 10, UI.GOLD)
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return label
	var inspect := Button.new()
	inspect.text = house_name + "  ›"
	inspect.alignment = HORIZONTAL_ALIGNMENT_LEFT
	inspect.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	inspect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspect.tooltip_text = "Inspect %s's squad and formation" % house_name
	inspect.set_meta("rival_house_id", row["id"])
	UI.style_header_action(inspect)
	inspect.custom_minimum_size.y = 26
	inspect.add_theme_font_size_override("font_size", 10)
	inspect.add_theme_color_override("font_color", Color(row["color"]))
	inspect.pressed.connect(_open_rival_inspector.bind(str(row["id"])))
	return inspect


func _open_rival_inspector(house_id: String) -> void:
	var house: Dictionary = _camp.get_rival_house(house_id)
	if house.is_empty():
		return
	if is_instance_valid(_circuit_popup):
		_circuit_popup.hide()
	var inspector := preload("res://scripts/rival_inspector.gd").new(house, _camp.get_rival_fallen(house_id))
	add_child(inspector)
	inspector.popup_centered(Vector2i(930, 568))


func _refresh_circuit_section() -> void:
	if _circuit_box == null:
		return
	UI.clear_children(_circuit_box)
	_circuit_box.add_child(UI.label("CIRCUIT STANDINGS", 13, UI.GOLD))
	_circuit_box.add_child(UI.label("Your record: %s    Rank %d" % [_camp.circuit_record_text(), _circuit_player_rank()], 9, UI.MUTED))
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 4)
	for text in ["#", "HOUSE", "P", "W-L", "PTS", "RIV"]:
		var label := UI.label(text, 8, UI.DIM)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL if text == "HOUSE" else Control.SIZE_FILL
		label.custom_minimum_size = Vector2(0, 0) if text == "HOUSE" else Vector2(28 if text == "#" else 34, 0)
		header.add_child(label)
	_circuit_box.add_child(header)
	for row in _camp.get_circuit_standings():
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 4)
		var rank := UI.label("#%d" % int(row.get("rank", 0)), 8, UI.GOLD if bool(row.get("is_player", false)) else UI.MUTED)
		rank.custom_minimum_size = Vector2(28, 0)
		line.add_child(rank)
		line.add_child(_circuit_house_cell(row))
		for value in [str(row.get("played", 0)), "%d-%d" % [int(row.get("wins", 0)), int(row.get("losses", 0))], str(row.get("points", 0)), str(row.get("rivalry", 0))]:
			var cell := UI.label(str(value), 8, UI.MUTED)
			cell.custom_minimum_size = Vector2(34, 0)
			line.add_child(cell)
		_circuit_box.add_child(line)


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
		button.text = "%s, %d\n%s %s  /  %s  /  %s" % [
			str(fighter.name),
			fighter.age,
			str(fighter.role),
			fighter.role_affinity_stars(fighter.combat_role()),
			service,
			fighter.fatigue_badge(),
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
	_detail_body.add_child(UI.label("ROLE: %s %s  /  SLOT: %s" % [
		fighter.combat_role(),
		fighter.role_affinity_stars(fighter.combat_role()),
		TacticalData.slot_label(str(fighter.tactical_slot)),
	], 10, UI.GOLD))
	_detail_body.add_child(UI.label("ROLE AFFINITIES", 8, UI.DIM))
	for row_id in TacticalData.ROWS:
		var parts: Array[String] = []
		for role_id in TacticalData.roles_for_row(row_id):
			parts.append("%s %s" % [str(role_id), fighter.role_affinity_stars(str(role_id))])
		var row_label := UI.label("%s: %s" % [
			str(TacticalData.ROW_LABELS.get(row_id, row_id)).to_upper(),
			"  ·  ".join(parts),
		], 8, UI.MUTED)
		row_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row_label.tooltip_text = TacticalData.role_tooltip(str(fighter.combat_role()))
		_detail_body.add_child(row_label)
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
	var list_button := Button.new()
	list_button.text = "LIST FOR SALE"
	list_button.tooltip_text = "Set a custom asking price and attract rival-house offers over advancing days."
	list_button.custom_minimum_size = Vector2(0, 28)
	list_button.disabled = _camp.lineup.has(str(fighter.id))
	list_button.focus_mode = Control.FOCUS_ALL
	list_button.pressed.connect(_open_listing_popup.bind(fighter))
	UI.style_secondary_button(list_button)
	list_button.add_theme_font_size_override("font_size", 9)
	list_button.add_theme_color_override("font_color", UI.GOLD)
	actions.add_child(list_button)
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
		var slot := UI.label(TacticalData.slot_short(TacticalData.default_slots()[index]), 9, UI.DIM)
		slot.custom_minimum_size = Vector2(42, 0)
		hbox.add_child(slot)
		var fighter = null
		if index < _camp.lineup.size():
			fighter = _camp.find_gladiator(str(_camp.lineup[index]))
		if fighter != null:
			row.tooltip_text = Tips.fighter(fighter)
			slot.text = TacticalData.slot_short(str(fighter.tactical_slot))
			slot.custom_minimum_size = Vector2(52, 0)
			var condition: String = fighter.fatigue_badge()
			if fighter.injury_days > 0:
				condition = "INJURED %dD · %s" % [fighter.injury_days, fighter.fatigue_badge()]
			elif fighter.is_fatigue_blocked():
				condition = "REST REQUIRED · %s" % fighter.fatigue_badge()
			var info := VBoxContainer.new()
			info.add_theme_constant_override("separation", 0)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var name_label := UI.label(str(fighter.name), 9, UI.TEXT)
			if fighter.fatigue_state() == "Exhausted" or fighter.injury_days > 0:
				name_label.add_theme_color_override("font_color", UI.WARNING)
			elif fighter.fatigue_state() == "Tired":
				name_label.add_theme_color_override("font_color", UI.GOLD)
			info.add_child(name_label)
			info.add_child(UI.label("%s %s · %s · %d · %s" % [
				fighter.combat_role(),
				fighter.role_affinity_stars(fighter.combat_role()),
				condition,
				fighter.stat_total(),
				fighter.star_text(),
			], 8, UI.MUTED))
			hbox.add_child(info)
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
			var readiness: Dictionary = _camp.can_launch_pending_match()
			fight.disabled = not readiness["ok"]
			_tournament_box.add_child(fight)
			if fight.disabled:
				_add_bout_warning(readiness["message"])
		else:
			var readiness: Dictionary = _camp.validate_lineup()
			if not readiness["ok"]:
				_add_bout_warning(readiness["message"])
			var prepare := Button.new()
			prepare.text = "PREPARE NEXT BOUT"
			prepare.custom_minimum_size = Vector2(0, 30)
			prepare.focus_mode = Control.FOCUS_ALL
			prepare.disabled = not readiness["ok"]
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
	UI.clear_children(_debrief_box)
	if not _camp.match_history.is_empty():
		var entry: Dictionary = _camp.match_history.back()
		if entry.has("debrief"):
			var card := preload("res://scripts/bout_debrief_card.gd").new(
				entry, _camp.date_label(entry["day"]), _debrief_next_step(), _switch_section)
			_debrief_box.add_child(card)
	_log_label.clear()
	for line in _camp.recent_log(6):
		var raw := str(line)
		var split_index := raw.find("] ")
		if raw.begins_with("[") and split_index > 0:
			_log_label.append_text("[color=#%s][b]%s[/b][/color]  %s\n" % [
				UI.GOLD.to_html(false),
				raw.substr(0, split_index + 1),
				raw.substr(split_index + 2),
			])
		else:
			_log_label.append_text("[color=#%s]%s[/color]\n" % [UI.MUTED.to_html(false), raw])


func _debrief_next_step() -> Dictionary:
	if _camp.get_roster().size() < 4:
		return {"section": "scouting", "label": "OPEN SCOUTING", "message": "Recruit fighters to rebuild a lineup of four."}
	if not _camp.validate_lineup()["ok"]:
		var ready := 0
		for fighter in _camp.get_roster():
			if fighter.is_available():
				ready += 1
		if ready < 4:
			return {"section": "training", "label": "OPEN TRAINING & MEDICAL", "message": "Recover injured or exhausted fighters before the next bout."}
		return {"section": "tactics", "label": "REVIEW LINEUP", "message": "Rotate eligible fighters into the starting four."}
	if not _camp.tournament.is_empty() and _camp.pending_match.is_empty():
		return {"section": "schedule", "label": "OPEN SCHEDULE", "message": "The lineup is ready. Prepare the next bracket bout."}
	return {"section": "schedule", "label": "OPEN SCHEDULE", "message": "Review the next bout and its opponent."}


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
	var batch: Array = _camp.scout_batch_range()
	_scout_button.text = "SCOUT %s  —  %dG" % [region_name.to_upper(), _camp.scout_run_cost()]
	if _camp.scout_level <= 0:
		_scout_button.text = "HIRE A SCOUT FIRST"
		_scout_button.disabled = true
		_scout_level_label.text = "NO SCOUT NETWORK — HIRE Lv.1"
		_scout_upgrade_button.text = "HIRE %dG" % _camp.scout_upgrade_cost()
		_scout_upgrade_button.disabled = _camp.gold < _camp.scout_upgrade_cost()
		_scout_status.text = "No scout network. Hire a scout to generate prospect reports."
	else:
		var cap := float(CampManagerScript.SCOUT_STAR_CAPS.get(_camp.scout_level, 2.5))
		_scout_level_label.text = "SCOUT Lv. %d — %d–%d prospects / cap %.1f★" % [
			_camp.scout_level, int(batch[0]), int(batch[1]), cap
		]
		_scout_button.disabled = false
		if _camp.scout_level >= 5:
			_scout_upgrade_button.text = "MAX"
			_scout_upgrade_button.disabled = true
		else:
			_scout_upgrade_button.text = "UP %dG" % _camp.scout_upgrade_cost()
			_scout_upgrade_button.disabled = _camp.gold < _camp.scout_upgrade_cost()
		_scout_status.text = "%d report(s). Run cost %dG. Reports last %d days." % [
			_camp.get_recruits().size(),
			_camp.scout_run_cost(),
			CampManagerScript.REPORT_DAYS + _camp.facility_level("scout_hall"),
		]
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


func _select_tactical_slot(slot: String) -> void:
	var occupant := str(_camp.tactical_grid.get(slot, ""))
	if occupant.is_empty():
		return
	_tactics_selected = occupant
	_refresh_tactics()


func _select_tactical_fighter(fighter_id: String) -> void:
	if not _camp.lineup.has(fighter_id):
		_set_status("Drag a bench fighter onto the grid to activate them.", "warning")
		return
	_tactics_selected = fighter_id
	_refresh_tactics()


func get_slot_fighter(slot: String) -> String:
	return str(_camp.tactical_grid.get(slot, ""))


func make_drag_preview(fighter_id: String, source_slot: String = "") -> Control:
	var fighter = _camp.find_gladiator(fighter_id)
	var panel := UI.panel(UI.GOLD, UI.GOLD_BRIGHT, 6, 1)
	panel.custom_minimum_size = Vector2(180, 50)
	var pad := UI.padding(8, 5)
	var label := UI.label("%s\n%s %s" % [
		str(fighter.name) if fighter != null else "Fighter",
		str(fighter.combat_role()) if fighter != null else "",
		str(fighter.role_affinity_stars(fighter.combat_role())) if fighter != null else "",
	], 9, UI.BG)
	pad.add_child(label)
	panel.add_child(pad)
	return panel


func can_drop_to_slot(data, slot: String) -> bool:
	if not data is Dictionary or str(data.get("kind", "")) != "fighter":
		return false
	var fighter_id := str(data.get("fighter_id", ""))
	var fighter = _camp.find_gladiator(fighter_id)
	if fighter == null or not fighter.is_available():
		return false
	if str(data.get("origin", "")) == "roster" and not _camp.lineup.has(fighter_id):
		if str(_camp.tactical_grid.get(slot, "")).is_empty() and _camp.lineup.size() >= 4:
			return false
	return true


func on_tactics_drop(data, slot: String) -> void:
	if not data is Dictionary:
		return
	var fighter_id := str(data.get("fighter_id", ""))
	var result: Dictionary
	if str(data.get("origin", "")) == "slot":
		result = _camp.move_tactical_fighter(fighter_id, slot)
	else:
		result = _camp.put_fighter_in_slot(fighter_id, slot)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")
	if bool(result.get("ok", false)):
		_tactics_selected = fighter_id
	_refresh_all()


func on_tactics_bench_drop(data) -> void:
	if not data is Dictionary or str(data.get("origin", "")) != "slot":
		return
	var fighter_id := str(data.get("fighter_id", ""))
	var result: Dictionary = _camp.bench_tactical_fighter(fighter_id)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")
	_tactics_selected = ""
	_refresh_all()


func _on_tactics_role(role_id: String) -> void:
	if _tactics_selected.is_empty():
		return
	var result: Dictionary = _camp.assign_tactical_role(_tactics_selected, role_id)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")
	_refresh_all()


func _on_posture_pressed(plan_id: String) -> void:
	var result: Dictionary = _camp.set_tactical_posture(plan_id)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")
	_refresh_all()


func _on_upgrade_scout() -> void:
	var result: Dictionary = _camp.upgrade_scout()
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")
	_refresh_all()


func _on_upgrade_facility_inline(facility_id: String) -> void:
	var result: Dictionary = _camp.upgrade_facility(facility_id)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")
	_refresh_all()


func _on_buy_market(market_id: String) -> void:
	var result: Dictionary = _camp.buy_market_gladiator(market_id)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")
	_refresh_all()


func _on_unlist(fighter_id: String) -> void:
	var result: Dictionary = _camp.unlist_gladiator(fighter_id)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")
	_refresh_all()


func _on_accept_offer(offer_id: String) -> void:
	var result: Dictionary = _camp.accept_transfer_offer(offer_id)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")
	_refresh_all()


func _on_reject_offer(offer_id: String) -> void:
	_camp.reject_transfer_offer(offer_id)
	_refresh_all()


func _open_listing_popup(fighter) -> void:
	if _listing_popup != null:
		_listing_popup.queue_free()
	_listing_popup = PopupPanel.new()
	_listing_popup.transparent_bg = false
	add_child(_listing_popup)
	var panel := UI.panel(UI.PANEL, UI.BORDER, 10)
	var pad := UI.padding(16, 12)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	box.add_child(UI.label("SET ASKING PRICE", 15, UI.GOLD))
	box.add_child(UI.label("%s, %d  /  %s  /  %s" % [str(fighter.name), fighter.age, str(fighter.role), fighter.star_text()], 10, UI.TEXT))
	var guide: int = _camp.market_value(fighter)
	box.add_child(UI.label("Estimated market value: %dG. Fair or competitive prices attract rival offers; overpricing reduces interest." % guide, 9, UI.MUTED))
	_listing_price = SpinBox.new()
	_listing_price.min_value = 1
	_listing_price.max_value = 5000
	_listing_price.step = 5
	_listing_price.value = guide
	_listing_price.custom_minimum_size = Vector2(180, 32)
	box.add_child(_listing_price)
	var list_button := Button.new()
	list_button.text = "LIST FOR SALE"
	list_button.custom_minimum_size = Vector2(0, 34)
	list_button.pressed.connect(_on_confirm_listing.bind(fighter))
	UI.style_primary_button(list_button)
	box.add_child(list_button)
	var close := Button.new()
	close.text = "CANCEL"
	close.pressed.connect(_listing_popup.hide)
	UI.style_secondary_button(close)
	box.add_child(close)
	pad.add_child(box)
	panel.add_child(pad)
	_listing_popup.add_child(panel)
	_listing_popup.popup_centered(Vector2i(420, 300))


func _on_confirm_listing(fighter) -> void:
	var result: Dictionary = _camp.list_gladiator(fighter, int(_listing_price.value))
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")
	if bool(result.get("ok", false)) and _listing_popup != null:
		_listing_popup.hide()
	_refresh_all()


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
	var batch: Array = _camp.scout_region(_camp.selected_region())
	if batch.is_empty():
		_set_status("The scouts returned empty-handed — check your treasury.", "warning")
		return
	_set_status("Scouts returned with %d prospects from %s. Run cost %dG." % [batch.size(), RegionsData.region_name(_camp.selected_region()), _camp.scout_run_cost()], "success")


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
	box.add_child(UI.label("CIRCUIT STANDINGS", 20, UI.GOLD))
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
		label.custom_minimum_size = Vector2(0, 0) if header_text == "HOUSE" else Vector2(30 if header_text == "#" else 62, 0)
		header.add_child(label)
	box.add_child(header)
	for row in _camp.get_circuit_standings():
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		var rank := UI.label("#%d" % int(row.get("rank", 0)), 9, UI.GOLD if bool(row.get("is_player", false)) else UI.MUTED)
		rank.custom_minimum_size = Vector2(30, 0)
		line.add_child(rank)
		line.add_child(_circuit_house_cell(row))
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
		_on_fight()


func _on_calendar_skip(event_id: String) -> void:
	var result: Dictionary = _camp.decline_calendar_event(event_id)
	_set_status(str(result.get("message", "")), "success" if bool(result.get("ok", false)) else "warning")


func _add_bout_warning(message: String) -> void:
	var warning := UI.label(message, 10, UI.WARNING)
	warning.name = "BoutEligibility"
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tournament_box.add_child(warning)


func _on_fight() -> void:
	var readiness: Dictionary = _camp.can_launch_pending_match()
	if not readiness["ok"]:
		_set_status(readiness["message"], "warning")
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


func _on_save_slot(slot: String) -> void:
	if not GameState.saves.has_slot(slot):
		_save_to_slot(slot)
		return
	var confirmation := ConfirmationDialog.new()
	confirmation.title = "Overwrite campaign"
	confirmation.dialog_text = "Replace the campaign in slot %s?" % slot.trim_prefix("slot-")
	confirmation.ok_button_text = "Overwrite"
	confirmation.confirmed.connect(_save_to_slot.bind(slot))
	confirmation.confirmed.connect(confirmation.queue_free)
	confirmation.canceled.connect(confirmation.queue_free)
	add_child(confirmation)
	confirmation.popup_centered()


func _save_to_slot(slot: String) -> void:
	var result := GameState.save_slot(slot)
	_set_status(result["message"], "success" if result["ok"] else "warning")


func _open_quit_to_title() -> void:
	var dialog := preload("res://scripts/quit_to_title.gd").new()
	add_child(dialog)
	dialog.popup_centered(Vector2i(460, 166))
