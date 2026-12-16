extends Control

const CombatEngineScript := preload("res://scripts/combat_engine.gd")
const TacticalData := preload("res://scripts/tactical_roles.gd")
const MatchFxScript := preload("res://scripts/match_fx.gd")
const UI := preload("res://scripts/ui_kit.gd")
const Tips := preload("res://scripts/tooltips.gd")
const Tactics := preload("res://scripts/tactics.gd")

const CAMP_SCENE := "res://scenes/camp_screen.tscn"

var _camp
var _engine
var _fx
var _log: RichTextLabel
var _banner: PanelContainer
var _banner_title: Label
var _banner_detail: Label
var _banner_tween: Tween
var _flash: ColorRect
var _flash_tween: Tween
var _surrender_button: Button
var _return_button: Button
var _speed_buttons: Dictionary = {}
var _intensity_label: Label
var _intensity_bar: ProgressBar
var _favor_label: Label
var _favor_bar: ProgressBar
var _stage_label: Label
var _arena_label: Label
var _status_label: Label
var _round_label: Label
var _round_gauge: ProgressBar
var _tactic_buttons: Dictionary = {}
var _tactic_status: Label
var _result_overlay: Control
var _result_title: Label
var _result_body: Label
var _result_return: Button
var _live_tactics_popup: PopupPanel
var _live_tactics_grid: GridContainer
var _live_tactics_info: VBoxContainer
var _live_tactics_roles: VBoxContainer
var _live_selected: String = ""
var _player_cards: Dictionary = {}
var _enemy_cards: Dictionary = {}
var _logged_events: int = 0
var _resolved: bool = false
var _pace: float = 1.0
var _round_active: bool = false
var _round_elapsed: float = 0.0
var _event_queue: Array[Dictionary] = []
var _event_cursor: int = 0
var _next_event_at: float = 1.8
var _ambient_index: int = 0
var _intermission: float = 1.0
var _hit_stop: float = 0.0
const AMBIENT_TIMES := [6.0, 12.5, 19.0, 25.0]


func _ready() -> void:
	_camp = GameState.camp
	if _camp == null:
		_build_fatal("Camp state is unavailable.")
		return
	if _camp.pending_match.is_empty():
		var entered: Dictionary = _camp.enter_tournament(0)
		if not bool(entered.get("ok", false)):
			_build_fatal(str(entered.get("message", "No match is scheduled.")))
			return
	var pending: Dictionary = _camp.pending_match
	if pending.is_empty():
		_build_fatal("No match is scheduled.")
		return
	_engine = CombatEngineScript.new()
	if not _engine.setup(
		pending.get("player", []),
		pending.get("enemy", []),
		str(pending.get("enemy_name", "Challengers")),
		pending.get("arena", {})
	):
		_build_fatal("The match could not be assembled.")
		return
	_engine.player_name = str(_camp.house_name)
	_engine.player_tactic = str(_camp.tactical_posture)
	_engine.crowd_favor = clampf((float(_camp.reputation) - 2.0) * 4.0, -12.0, 12.0)
	_engine.start()
	_build_ui(pending)
	_play_log_tail()
	_refresh_cards()
	_update_intensity()
	_update_crowd_favor()
	_update_round_clock()
	_status_label.text = "The gate is open. The first round begins shortly."
	_intermission = 1.2
	var default_pace := GameState.settings.combat_pace()
	if default_pace < 0:
		_fast_forward_match()
	elif default_pace != 1:
		_on_speed_pressed(default_pace)


func _process(delta: float) -> void:
	if _engine == null or _resolved:
		return
	if _hit_stop > 0.0:
		_hit_stop = maxf(0.0, _hit_stop - delta)
		return
	var paced_delta := delta * _pace
	if _intermission > 0.0:
		_intermission = maxf(0.0, _intermission - paced_delta)
		if _intermission <= 0.0:
			_begin_round()
		return
	if not _round_active:
		return
	_round_elapsed += paced_delta
	_update_round_clock()
	while _ambient_index < AMBIENT_TIMES.size() and _round_elapsed >= float(AMBIENT_TIMES[_ambient_index]):
		if _event_cursor >= _event_queue.size() or _next_event_at - _round_elapsed > 0.7:
			_append_quiet_beat()
		_ambient_index += 1
	while _event_cursor < _event_queue.size() and _round_elapsed >= _next_event_at:
		var event: Dictionary = _event_queue[_event_cursor]
		_event_cursor += 1
		_play_event(event)
		_schedule_next_event(event)
	if _round_elapsed >= CombatEngineScript.ROUND_SECONDS:
		while _event_cursor < _event_queue.size():
			_play_event(_event_queue[_event_cursor])
			_event_cursor += 1
		_complete_round()


func _begin_round() -> void:
	if _engine == null or _engine.is_finished:
		_finish_match()
		return
	var events: Array = _engine.advance_round()
	_event_queue.clear()
	for event in events:
		_event_queue.append(event)
	_event_cursor = 0
	_round_elapsed = 0.0
	_ambient_index = 0
	_next_event_at = 1.8
	_round_active = true
	_status_label.text = "Round %d begins. The crowd leans in." % _engine.round_number
	_update_round_clock()


func _complete_round() -> void:
	_round_active = false
	_refresh_cards()
	_update_intensity()
	if _engine.is_finished:
		_finish_match()
		return
	_status_label.text = "Round %d complete. The sand settles." % _engine.round_number
	_intermission = 1.2


func _build_ui(pending: Dictionary) -> void:
	var background := ColorRect.new()
	background.color = UI.BG
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	margin.add_child(page)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	var brand := VBoxContainer.new()
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.add_child(UI.label("%s  /  THE SAND" % str(_camp.house_name).to_upper(), 22, UI.GOLD))
	_stage_label = UI.label("%s  /  ROUND %d OF %d" % [
		str(pending.get("tier_name", "Arena")).to_upper(),
		int(pending.get("round", 1)),
		int(pending.get("rounds", 3)),
	], 11, UI.MUTED)
	brand.add_child(_stage_label)
	var arena_data: Dictionary = pending.get("arena", {})
	_arena_label = UI.label("ARENA: %s" % str(arena_data.get("name", "Packed Sand")).to_upper(), 10, UI.WARNING)
	_arena_label.tooltip_text = str(arena_data.get("description", "No arena modifiers."))
	brand.add_child(_arena_label)
	header.add_child(brand)
	var enemy_label := UI.label("VS  " + str(pending.get("enemy_name", "Challengers")).to_upper(), 13, Color(str(pending.get("house_color", "#e04433"))))
	enemy_label.tooltip_text = "Rival house of the arena circuit."
	header.add_child(enemy_label)
	page.add_child(header)
	page.add_child(UI.divider())

	var arena_columns := HBoxContainer.new()
	arena_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arena_columns.add_theme_constant_override("separation", 12)
	arena_columns.add_child(_build_team_column("player"))
	arena_columns.add_child(_build_center_column())
	arena_columns.add_child(_build_team_column("enemy"))
	page.add_child(arena_columns)

	_status_label = UI.label("The gate is open.", 11, UI.MUTED)
	page.add_child(_status_label)

	_flash = ColorRect.new()
	_flash.color = Color(1.0, 0.24, 0.14, 1.0)
	_flash.modulate.a = 0.0
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.z_index = 4
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_flash)

	_fx = MatchFxScript.new()
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.z_index = 5
	add_child(_fx)

	_build_result_overlay()


func _build_result_overlay() -> void:
	_result_overlay = Control.new()
	_result_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_result_overlay.z_index = 10
	_result_overlay.visible = false
	add_child(_result_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.01, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_overlay.add_child(center)
	var panel := UI.panel(UI.PANEL, UI.BORDER, 14)
	panel.custom_minimum_size = Vector2(660, 0)
	var padding := UI.padding(26, 20)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_result_title = UI.label("MATCH COMPLETE", 30, UI.GOLD)
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_result_title)
	_result_body = UI.label("", 12, UI.TEXT)
	_result_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_body.custom_minimum_size = Vector2(600, 0)
	box.add_child(_result_body)
	_result_return = Button.new()
	_result_return.text = "RETURN TO CAMP"
	_result_return.custom_minimum_size = Vector2(220, 42)
	_result_return.focus_mode = Control.FOCUS_ALL
	_result_return.pressed.connect(_return_to_camp)
	UI.style_primary_button(_result_return)
	box.add_child(_result_return)
	padding.add_child(box)
	panel.add_child(padding)
	center.add_child(panel)


func _build_team_column(side: String) -> Control:
	var panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	panel.custom_minimum_size = Vector2(240, 0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var padding := UI.padding(12, 10)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	padding.add_child(body)
	panel.add_child(padding)
	var title := str(_camp.house_name).to_upper() if side == "player" else "ENEMY LUDUS"
	var title_color := UI.GOLD if side == "player" else UI.WARNING
	body.add_child(UI.label(title, 12, title_color))
	var cards_box := VBoxContainer.new()
	cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_box.add_theme_constant_override("separation", 7)
	body.add_child(cards_box)
	for entry in _engine.get_team_state(side):
		var card := _make_fighter_card(entry, side)
		cards_box.add_child(card["panel"])
		if side == "player":
			_player_cards[str(entry.get("id", ""))] = card
		else:
			_enemy_cards[str(entry.get("id", ""))] = card
	return panel


func _build_center_column() -> Control:
	var panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var padding := UI.padding(14, 10)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	padding.add_child(body)
	panel.add_child(padding)

	var intensity_row := HBoxContainer.new()
	intensity_row.add_theme_constant_override("separation", 10)
	var intensity_word := UI.label("INTENSITY", 11, UI.WARNING)
	intensity_word.tooltip_text = Tips.intensity()
	intensity_row.add_child(intensity_word)
	_intensity_label = UI.label("10", 16, UI.TEXT)
	_intensity_label.tooltip_text = Tips.intensity()
	intensity_row.add_child(_intensity_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intensity_row.add_child(spacer)
	var crowd_hint := UI.label("THE CROWD DEMANDS BLOOD", 9, UI.MUTED)
	crowd_hint.tooltip_text = Tips.intensity()
	intensity_row.add_child(crowd_hint)
	body.add_child(intensity_row)

	_intensity_bar = ProgressBar.new()
	_intensity_bar.max_value = 100
	_intensity_bar.value = 10
	_intensity_bar.show_percentage = false
	_intensity_bar.custom_minimum_size = Vector2(0, 7)
	_intensity_bar.tooltip_text = Tips.intensity()
	_intensity_bar.add_theme_stylebox_override("background", UI.panel_style(Color("#2a211b"), Color(0, 0, 0, 0), 3, 0))
	_intensity_bar.add_theme_stylebox_override("fill", UI.panel_style(Color("#b24a3d"), Color(0, 0, 0, 0), 3, 0))
	body.add_child(_intensity_bar)

	var favor_row := HBoxContainer.new()
	favor_row.add_theme_constant_override("separation", 8)
	var favor_word := UI.label("CROWD", 9, UI.MUTED)
	favor_word.tooltip_text = "Crowd favor swings toward the side landing hits, crits, and kills. A favored side gets a small hit, crit, and damage bonus."
	favor_row.add_child(favor_word)
	_favor_label = UI.label("SPLIT", 9, UI.TEXT)
	_favor_label.tooltip_text = favor_word.tooltip_text
	_favor_label.custom_minimum_size = Vector2(160, 0)
	favor_row.add_child(_favor_label)
	_favor_bar = ProgressBar.new()
	_favor_bar.min_value = 0
	_favor_bar.max_value = 200
	_favor_bar.value = 100
	_favor_bar.show_percentage = false
	_favor_bar.custom_minimum_size = Vector2(0, 8)
	_favor_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_favor_bar.tooltip_text = favor_word.tooltip_text
	_favor_bar.add_theme_stylebox_override("background", UI.panel_style(Color("#2a211b"), Color(0, 0, 0, 0), 4, 0))
	_favor_bar.add_theme_stylebox_override("fill", UI.panel_style(UI.GOLD, Color(0, 0, 0, 0), 4, 0))
	favor_row.add_child(_favor_bar)
	body.add_child(favor_row)

	var clock_row := HBoxContainer.new()
	clock_row.add_theme_constant_override("separation", 8)
	_round_label = UI.label("ROUND 0 / %d" % CombatEngineScript.MAX_ROUNDS, 10, UI.MUTED)
	_round_label.tooltip_text = "Matches are capped at up to %d rounds. A side falling ends the bout early." % CombatEngineScript.MAX_ROUNDS
	clock_row.add_child(_round_label)
	var gauge_label := UI.label("ROUND DRAIN", 9, UI.DIM)
	gauge_label.tooltip_text = "The bar drains as the round clock runs down. At x0 it freezes."
	clock_row.add_child(gauge_label)
	_round_gauge = ProgressBar.new()
	_round_gauge.max_value = CombatEngineScript.ROUND_SECONDS
	_round_gauge.value = CombatEngineScript.ROUND_SECONDS
	_round_gauge.show_percentage = false
	_round_gauge.custom_minimum_size = Vector2(0, 12)
	_round_gauge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_round_gauge.tooltip_text = "Round progress gauge. It drains over the round; x0 freezes it."
	_round_gauge.add_theme_stylebox_override("background", UI.panel_style(Color("#2a211b"), Color(0, 0, 0, 0), 5, 0))
	_round_gauge.add_theme_stylebox_override("fill", UI.panel_style(Color("#d6b36b"), Color(0, 0, 0, 0), 5, 0))
	clock_row.add_child(_round_gauge)
	body.add_child(clock_row)

	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 4)
	var speed_label := UI.label("SPEED", 9, UI.MUTED)
	speed_label.tooltip_text = Tips.pace()
	speed_row.add_child(speed_label)
	var speed_group := ButtonGroup.new()
	speed_group.allow_unpress = false
	for speed_value in [0, 1, 2, 5, 10]:
		var speed_button := Button.new()
		speed_button.text = "x%d" % speed_value
		speed_button.tooltip_text = "x0 freezes the match. x1 is normal speed; higher values accelerate the round simulation and cinematic pacing."
		speed_button.toggle_mode = true
		speed_button.button_group = speed_group
		speed_button.custom_minimum_size = Vector2(44, 24)
		speed_button.focus_mode = Control.FOCUS_ALL
		speed_button.set_pressed_no_signal(speed_value == 1)
		speed_button.pressed.connect(_on_speed_pressed.bind(speed_value))
		UI.style_region_button(speed_button)
		speed_button.add_theme_font_size_override("font_size", 9)
		speed_row.add_child(speed_button)
		_speed_buttons[speed_value] = speed_button
	var speed_spacer := Control.new()
	speed_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speed_row.add_child(speed_spacer)
	body.add_child(speed_row)

	var tactics_panel := UI.panel(UI.CARD_INNER, UI.BORDER, 7)
	var tactics_pad := UI.padding(8, 5)
	var tactics_box := VBoxContainer.new()
	tactics_box.add_theme_constant_override("separation", 3)
	tactics_pad.add_child(tactics_box)
	tactics_panel.add_child(tactics_pad)
	tactics_box.add_child(UI.label("TACTICS  /  CLICK ANYTIME TO CHANGE PLAN", 9, UI.GOLD))
	var tactic_row := HBoxContainer.new()
	tactic_row.add_theme_constant_override("separation", 4)
	var tactic_group := ButtonGroup.new()
	tactic_group.allow_unpress = false
	for plan_id in Tactics.ORDER:
		var plan: Dictionary = Tactics.get_plan(str(plan_id))
		var tactic_button := Button.new()
		tactic_button.text = str(plan.get("name", plan_id))
		tactic_button.tooltip_text = "%s\n%s\n%s" % [
			str(plan.get("name", "")),
			str(plan.get("summary", "")),
			str(plan.get("tradeoff", "")),
		]
		tactic_button.toggle_mode = true
		tactic_button.button_group = tactic_group
		tactic_button.custom_minimum_size = Vector2(0, 28)
		tactic_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tactic_button.focus_mode = Control.FOCUS_ALL
		tactic_button.set_pressed_no_signal(str(plan_id) == "balanced")
		tactic_button.pressed.connect(_on_tactic_pressed.bind(str(plan_id)))
		UI.style_region_button(tactic_button)
		tactic_button.add_theme_font_size_override("font_size", 8)
		tactic_row.add_child(tactic_button)
		_tactic_buttons[str(plan_id)] = tactic_button
	tactics_box.add_child(tactic_row)
	_tactic_status = UI.label("PLAN: BALANCED — no bonuses or penalties.", 9, UI.MUTED)
	_tactic_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tactics_box.add_child(_tactic_status)
	var live_tactics := Button.new()
	live_tactics.text = "ADJUST FORMATION / ROLES"
	live_tactics.custom_minimum_size = Vector2(0, 30)
	live_tactics.tooltip_text = "Pause with x0, then reposition fighters on the 3x3 grid or change their tactical roles between blows."
	live_tactics.pressed.connect(_open_live_tactics)
	UI.style_secondary_button(live_tactics)
	tactics_box.add_child(live_tactics)
	body.add_child(tactics_panel)

	_banner = UI.panel(Color("#4b1111"), Color("#e04433"), 8, 2)
	_banner.custom_minimum_size = Vector2(0, 82)
	_banner.modulate.a = 0.0
	var banner_pad := UI.padding(14, 10)
	var banner_box := VBoxContainer.new()
	banner_box.add_theme_constant_override("separation", 1)
	_banner_title = UI.label("", 26, Color("#ffe3d8"))
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_detail = UI.label("", 11, Color("#ffb9a8"))
	_banner_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner_box.add_child(_banner_title)
	banner_box.add_child(_banner_detail)
	banner_pad.add_child(banner_box)
	_banner.add_child(banner_pad)
	body.add_child(_banner)

	var log_panel := UI.panel(UI.CARD_INNER, UI.BORDER, 8)
	log_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var log_pad := UI.padding(10, 8)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.fit_content = false
	_log.scroll_following = true
	_log.custom_minimum_size = Vector2(0, 180)
	_log.add_theme_font_size_override("normal_font_size", 12)
	_log.add_theme_color_override("default_color", UI.TEXT)
	log_pad.add_child(_log)
	log_panel.add_child(log_pad)
	body.add_child(log_panel)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	_surrender_button = Button.new()
	_surrender_button.text = "SURRENDER"
	_surrender_button.custom_minimum_size = Vector2(132, 40)
	_surrender_button.tooltip_text = Tips.surrender()
	_surrender_button.focus_mode = Control.FOCUS_ALL
	_surrender_button.pressed.connect(_on_surrender)
	UI.style_secondary_button(_surrender_button)
	_surrender_button.add_theme_color_override("font_color", UI.WARNING)
	_surrender_button.add_theme_color_override("font_hover_color", UI.BG)
	actions.add_child(_surrender_button)

	_return_button = Button.new()
	_return_button.text = "RETURN TO CAMP"
	_return_button.custom_minimum_size = Vector2(172, 40)
	_return_button.visible = false
	_return_button.focus_mode = Control.FOCUS_ALL
	_return_button.pressed.connect(_return_to_camp)
	UI.style_primary_button(_return_button)
	actions.add_child(_return_button)
	body.add_child(actions)
	return panel


func _make_fighter_card(entry: Dictionary, side: String) -> Dictionary:
	var panel := UI.panel(UI.CARD, UI.BORDER, 8)
	panel.tooltip_text = Tips.match_fighter(entry)
	var padding := UI.padding(10, 7)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	padding.add_child(box)
	panel.add_child(padding)

	var top := HBoxContainer.new()
	var name_label := UI.label("%s, %d" % [str(entry.get("name", "")), int(entry.get("age", 0))], 15, UI.TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	var star_label := UI.label("%.1f★" % float(entry.get("stars", 0.5)), 10, UI.GOLD)
	star_label.tooltip_text = "Weighted gladiator rating: stats, role, traits, scars, wins, and regional lore."
	top.add_child(star_label)
	var role_label := UI.label(str(entry.get("role", "")).to_upper(), 9, UI.role_color(str(entry.get("role", ""))))
	role_label.tooltip_text = Tips.role(str(entry.get("role", "")))
	top.add_child(role_label)
	box.add_child(top)

	var meta_label := UI.label("%s·%s  /  %s %s  /  %s %d" % [
		str(entry.get("position", "")).to_upper(),
		str(entry.get("lane", "center")).left(1).to_upper(),
		str(entry.get("tactical_role", "Duelist")),
		"★".repeat(int(entry.get("affinity", 1))) + "☆".repeat(5 - int(entry.get("affinity", 1))),
		str(entry.get("fatigue_state", "Fresh")).to_upper(),
		int(entry.get("fatigue", 0)),
	], 8, UI.MUTED)
	meta_label.tooltip_text = str(entry.get("fatigue_penalty", "Fresh — no fatigue penalty.")) + "\n" + str(entry.get("tactical_role", "")) + " role: " + str(entry.get("role_data", {}).get("summary", "")) + "\nAffinity: " + str(entry.get("affinity", 1)) + "/5"
	var fatigue_state := str(entry.get("fatigue_state", "Fresh"))
	if fatigue_state == "Exhausted":
		meta_label.add_theme_color_override("font_color", UI.WARNING)
	elif fatigue_state == "Tired":
		meta_label.add_theme_color_override("font_color", UI.GOLD)
	box.add_child(meta_label)

	var hp_row := HBoxContainer.new()
	var hp_bar := ProgressBar.new()
	hp_bar.max_value = int(entry.get("max_hp", 100))
	hp_bar.value = int(entry.get("hp", 100))
	hp_bar.show_percentage = false
	hp_bar.custom_minimum_size = Vector2(0, 8)
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_bar.add_theme_stylebox_override("background", UI.panel_style(Color("#2a211b"), Color(0, 0, 0, 0), 3, 0))
	hp_bar.add_theme_stylebox_override("fill", UI.panel_style(UI.SUCCESS if side == "player" else UI.WARNING, Color(0, 0, 0, 0), 3, 0))
	hp_row.add_child(hp_bar)
	var hp_label := UI.label("%d/%d" % [int(entry.get("hp", 0)), int(entry.get("max_hp", 0))], 9, UI.MUTED)
	hp_row.add_child(hp_label)
	box.add_child(hp_row)

	return {
		"panel": panel,
		"hp_bar": hp_bar,
		"hp_label": hp_label,
		"meta": meta_label,
		"position": str(entry.get("position", "")),
		"lane": str(entry.get("lane", "center")),
		"tactical_role": str(entry.get("tactical_role", "Duelist")),
		"affinity": int(entry.get("affinity", 1)),
		"fatigue_state": fatigue_state,
		"fatigue": int(entry.get("fatigue", 0)),
	}


func _schedule_next_event(current: Dictionary) -> void:
	if _event_cursor >= _event_queue.size():
		return
	var next: Dictionary = _event_queue[_event_cursor]
	var gap := randf_range(2.0, 3.2)
	if bool(current.get("highlight", false)):
		gap = 0.45
	elif bool(next.get("highlight", false)) or str(next.get("tone", "")) in ["crit", "death"]:
		gap = 0.4
	elif str(current.get("tone", "")) in ["crit", "death"]:
		gap = 0.7
	_next_event_at = minf(CombatEngineScript.ROUND_SECONDS - 0.25, _round_elapsed + gap)


func _append_quiet_beat() -> void:
	var beats: Array = Tips.QUIET_BEATS
	var text := str(beats[randi_range(0, beats.size() - 1)])
	_log.append_text("[color=#%s][i]%s[/i][/color]\n" % [UI.DIM.to_html(false), text])


func _update_round_clock() -> void:
	if _round_label == null or _round_gauge == null:
		return
	var shown_round := maxi(1, _engine.round_number)
	_round_label.text = "ROUND %d / %d" % [shown_round, CombatEngineScript.MAX_ROUNDS]
	if _round_active:
		_round_gauge.value = maxf(0.0, CombatEngineScript.ROUND_SECONDS - _round_elapsed)
	elif _engine.is_finished:
		_round_gauge.value = 0.0
	else:
		_round_gauge.value = CombatEngineScript.ROUND_SECONDS


func _open_live_tactics() -> void:
	if _engine == null or _resolved:
		return
	if _live_tactics_popup != null:
		_live_tactics_popup.queue_free()
	_live_tactics_popup = PopupPanel.new()
	_live_tactics_popup.transparent_bg = false
	add_child(_live_tactics_popup)
	var panel := UI.panel(UI.PANEL, UI.BORDER, 10)
	panel.custom_minimum_size = Vector2(620, 520)
	var pad := UI.padding(14, 12)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(UI.label("LIVE FORMATION / ROLES", 16, UI.GOLD))
	box.add_child(UI.label("Click a fighter, then a slot to move or swap. Roles apply immediately.", 9, UI.MUTED))
	_live_tactics_grid = GridContainer.new()
	_live_tactics_grid.columns = 3
	_live_tactics_grid.add_theme_constant_override("h_separation", 4)
	_live_tactics_grid.add_theme_constant_override("v_separation", 4)
	box.add_child(_live_tactics_grid)
	_live_tactics_info = VBoxContainer.new()
	box.add_child(_live_tactics_info)
	_live_tactics_roles = VBoxContainer.new()
	box.add_child(_live_tactics_roles)
	var close := Button.new()
	close.text = "CLOSE"
	close.custom_minimum_size = Vector2(0, 30)
	close.pressed.connect(_live_tactics_popup.hide)
	UI.style_secondary_button(close)
	box.add_child(close)
	pad.add_child(box)
	panel.add_child(pad)
	_live_tactics_popup.add_child(panel)
	_live_tactics_popup.popup_centered(Vector2i(660, 580))
	_refresh_live_tactics()


func _refresh_live_tactics() -> void:
	if _live_tactics_grid == null:
		return
	if _live_selected.is_empty() and not _engine.player_team.is_empty():
		_live_selected = str(_engine.player_team[0].gladiator.id)
	UI.clear_children(_live_tactics_grid)
	for slot_id in TacticalData.SLOTS:
		var combatant = null
		for candidate in _engine.player_team:
			if candidate.tactical_slot == str(slot_id):
				combatant = candidate
				break
		var button := Button.new()
		if combatant != null:
			button.text = "%s\n%s %s\n%s" % [
				str(combatant.gladiator.name),
				str(combatant.role_id),
				combatant.gladiator.role_affinity_stars(str(combatant.role_id)),
				TacticalData.slot_label(str(slot_id)),
			]
		else:
			button.text = "EMPTY\n%s" % TacticalData.slot_label(str(slot_id))
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(130, 62)
		button.add_theme_font_size_override("font_size", 8)
		button.set_pressed_no_signal(combatant != null and str(combatant.gladiator.id) == _live_selected)
		if combatant != null:
			button.tooltip_text = TacticalData.role_tooltip(combatant.role_id)
		button.pressed.connect(_on_live_slot.bind(str(slot_id)))
		UI.style_region_button(button)
		_live_tactics_grid.add_child(button)
	UI.clear_children(_live_tactics_info)
	var selected = null
	for combatant in _engine.player_team:
		if str(combatant.gladiator.id) == _live_selected:
			selected = combatant
			break
	if selected != null:
		_live_tactics_info.add_child(UI.label("%s  /  %s %s  /  %s" % [
			str(selected.gladiator.name),
			selected.role_id,
			selected.gladiator.role_affinity_stars(selected.role_id),
			TacticalData.slot_label(selected.tactical_slot),
		], 9, UI.TEXT))
	var next_fighter := Button.new()
	next_fighter.text = "SELECT NEXT FIGHTER"
	next_fighter.custom_minimum_size = Vector2(0, 24)
	next_fighter.pressed.connect(_cycle_live_selection)
	UI.style_secondary_button(next_fighter)
	_live_tactics_info.add_child(next_fighter)
	UI.clear_children(_live_tactics_roles)
	var row_id := TacticalData.slot_row(selected.tactical_slot) if selected != null else ""
	if selected != null:
		_live_tactics_roles.add_child(UI.label("ROW LOCKED: %s" % str(TacticalData.ROW_LABELS.get(row_id, row_id)).to_upper(), 8, UI.WARNING))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		for role_id in TacticalData.roles_for_row(row_id):
			var role_button := Button.new()
			role_button.text = "%s %s" % [str(role_id), selected.gladiator.role_affinity_stars(str(role_id))]
			role_button.custom_minimum_size = Vector2(0, 24)
			role_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			role_button.add_theme_font_size_override("font_size", 8)
			role_button.tooltip_text = TacticalData.role_tooltip(str(role_id))
			role_button.pressed.connect(_on_live_role.bind(str(role_id)))
			UI.style_region_button(role_button)
			row.add_child(role_button)
		_live_tactics_roles.add_child(row)


func _cycle_live_selection() -> void:
	if _engine == null or _engine.player_team.is_empty():
		return
	var index := 0
	for offset in _engine.player_team.size():
		if str(_engine.player_team[offset].gladiator.id) == _live_selected:
			index = (offset + 1) % _engine.player_team.size()
			break
	_live_selected = str(_engine.player_team[index].gladiator.id)
	_refresh_live_tactics()


func _on_live_slot(slot: String) -> void:
	if _live_selected.is_empty():
		return
	if _engine.set_player_slot(_live_selected, slot):
		_status_label.text = "Formation shifted: %s." % TacticalData.slot_label(slot)
		_refresh_live_tactics()
		_refresh_cards()


func _on_live_role(role_id: String) -> void:
	if _live_selected.is_empty():
		return
	if _engine.set_player_role(_live_selected, role_id):
		_status_label.text = "Role changed to %s." % role_id
		_refresh_live_tactics()
		_refresh_cards()


func _on_speed_pressed(speed_value: int) -> void:
	_pace = float(speed_value)
	for button_speed in _speed_buttons:
		_speed_buttons[button_speed].set_pressed_no_signal(int(button_speed) == speed_value)
	if speed_value == 0:
		_status_label.text = "Match paused. Select x1 or higher to resume."
	else:
		_status_label.text = "Simulation speed set to x%d." % speed_value


func _on_tactic_pressed(plan_id: String) -> void:
	if _engine == null or _resolved:
		return
	if not _engine.set_player_tactic(plan_id):
		return
	for tactic_id in _tactic_buttons:
		_tactic_buttons[tactic_id].set_pressed_no_signal(str(tactic_id) == plan_id)
	var plan: Dictionary = Tactics.get_plan(plan_id)
	_tactic_status.text = "PLAN: %s — %s %s" % [
		str(plan.get("name", "")).to_upper(),
		str(plan.get("summary", "")),
		str(plan.get("tradeoff", "")),
	]
	_status_label.text = "Tactics changed mid-match to %s." % str(plan.get("name", ""))
	_log.append_text("[color=#%s][b]TACTICAL CHANGE — %s[/b]  %s[/color]\n" % [
		UI.GOLD.to_html(false),
		str(plan.get("name", "")).to_upper(),
		str(plan.get("tradeoff", "")),
	])


func _fast_forward_match() -> void:
	if _engine == null or _resolved:
		return
	_round_active = false
	_event_queue.clear()
	_intermission = 0.0
	var guard := 0
	while not _engine.is_finished and guard < 20:
		_engine.advance_round()
		_play_log_tail()
		guard += 1
	_refresh_cards()
	_update_intensity()
	_update_round_clock()
	_finish_match()


func _play_log_tail() -> void:
	while _logged_events < _engine.match_log.size():
		_play_event(_engine.match_log[_logged_events])


func _play_event(event: Dictionary) -> void:
	var tone := str(event.get("tone", "normal"))
	var text := str(event.get("text", ""))
	var bbcode := str(event.get("bbcode", text))
	var color := UI.TEXT
	match tone:
		"system":
			color = UI.MUTED
		"guard":
			color = UI.GOLD
		"miss":
			color = UI.MUTED
		"enemy", "death":
			color = UI.WARNING
		"crit", "highlight":
			color = Color("#ff6f56")
		"hit":
			color = UI.TEXT
	if bool(event.get("highlight", false)):
		_show_highlight(event)
		_fx.strike(str(event.get("target_side", "enemy")), tone == "crit" or tone == "death")
		if tone == "death":
			_fx.splatter(str(event.get("target_side", "enemy")))
		_pulse_feedback(tone)
	elif tone in ["hit", "crit"]:
		_fx.strike(str(event.get("target_side", "enemy")), tone == "crit")
		_pulse_feedback(tone)
	_apply_event_vitals(event)
	_log.append_text("[color=#%s]%s[/color]\n" % [color.to_html(false), bbcode])
	_logged_events += 1


func _apply_event_vitals(event: Dictionary) -> void:
	var target_id := str(event.get("target_id", ""))
	if target_id.is_empty():
		return
	var card: Dictionary = _player_cards.get(target_id, {})
	var side := "player"
	if card.is_empty():
		card = _enemy_cards.get(target_id, {})
		side = "enemy"
	if card.is_empty():
		return
	var hp := int(event.get("target_hp", 0))
	var max_hp := maxi(1, int(event.get("target_max_hp", 1)))
	var alive := bool(event.get("target_alive", true))
	var bar: ProgressBar = card["hp_bar"]
	bar.max_value = max_hp
	bar.value = hp
	card["hp_label"].text = "%d/%d" % [hp, max_hp]
	card["meta"].text = "%s·%s  /  %s %s  /  %s %d" % [
		str(card.get("position", "")).to_upper(),
		str(card.get("lane", "center")).left(1).to_upper(),
		"FALLEN" if not alive else str(card.get("tactical_role", "Duelist")),
		"★".repeat(int(card.get("affinity", 1))) + "☆".repeat(5 - int(card.get("affinity", 1))),
		str(card.get("fatigue_state", "Fresh")).to_upper(),
		int(card.get("fatigue", 0)),
	]
	card["panel"].modulate = Color(1, 1, 1, 1) if alive else Color(0.55, 0.5, 0.48, 0.8)
	var fill := UI.SUCCESS if side == "player" else UI.WARNING
	if float(hp) / max_hp <= 0.3:
		fill = Color("#d94935")
	bar.add_theme_stylebox_override("fill", UI.panel_style(fill, Color(0, 0, 0, 0), 3, 0))


func _pulse_feedback(tone: String) -> void:
	var strong := tone in ["crit", "death", "highlight"]
	_hit_stop = 0.16 if strong else 0.06
	if _flash == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash.modulate.a = 0.24 if strong else 0.12
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "modulate:a", 0.0, 0.22 if strong else 0.14)


func _show_highlight(event: Dictionary) -> void:
	if _banner == null:
		return
	_banner_title.text = str(event.get("title", "BIG MOMENT")).to_upper()
	_banner_detail.text = str(event.get("text", ""))
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner.modulate.a = 1.0
	_banner_tween = create_tween()
	var safe_pace := maxf(_pace, 0.25)
	_banner_tween.tween_interval(1.8 / safe_pace)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.5 / safe_pace)


func _refresh_cards() -> void:
	_update_team_cards("player", _player_cards)
	_update_team_cards("enemy", _enemy_cards)


func _update_team_cards(side: String, widgets: Dictionary) -> void:
	for entry in _engine.get_team_state(side):
		var card: Dictionary = widgets.get(str(entry.get("id", "")), {})
		if card.is_empty():
			continue
		var hp := int(entry.get("hp", 0))
		var max_hp := maxi(1, int(entry.get("max_hp", 1)))
		var alive := bool(entry.get("alive", true))
		var bar: ProgressBar = card["hp_bar"]
		bar.max_value = max_hp
		bar.value = hp
		card["hp_label"].text = "%d/%d" % [hp, max_hp]
		card["meta"].text = "%s·%s  /  %s %s  /  %s %d" % [
			str(entry.get("position", "")).to_upper(),
			str(entry.get("lane", "center")).left(1).to_upper(),
			"FALLEN" if not alive else str(entry.get("tactical_role", "Duelist")),
			"★".repeat(int(entry.get("affinity", 1))) + "☆".repeat(5 - int(entry.get("affinity", 1))),
			str(entry.get("fatigue_state", "Fresh")).to_upper(),
			int(entry.get("fatigue", 0)),
		]
		var fatigue_state := str(entry.get("fatigue_state", "Fresh"))
		card["meta"].add_theme_color_override("font_color", UI.WARNING if fatigue_state == "Exhausted" else (UI.GOLD if fatigue_state == "Tired" else UI.MUTED))
		card["panel"].modulate = Color(1, 1, 1, 1) if alive else Color(0.55, 0.5, 0.48, 0.8)
		var fill := UI.SUCCESS if side == "player" else UI.WARNING
		if float(hp) / max_hp <= 0.3:
			fill = Color("#d94935")
		bar.add_theme_stylebox_override("fill", UI.panel_style(fill, Color(0, 0, 0, 0), 3, 0))


func _update_intensity() -> void:
	var value: int = _engine.get_intensity()
	_intensity_label.text = str(value)
	_intensity_bar.value = value
	_update_crowd_favor()


func _update_crowd_favor() -> void:
	if _engine == null or _favor_bar == null:
		return
	var favor: int = _engine.get_crowd_favor()
	_favor_bar.value = favor + 100
	var fill := UI.GOLD if favor >= 0 else UI.WARNING
	_favor_bar.add_theme_stylebox_override("fill", UI.panel_style(fill, Color(0, 0, 0, 0), 4, 0))
	if absi(favor) < 5:
		_favor_label.text = "SPLIT"
		_favor_label.add_theme_color_override("font_color", UI.MUTED)
	elif favor > 0:
		_favor_label.text = "YOUR LUDUS +%d" % favor
		_favor_label.add_theme_color_override("font_color", UI.GOLD)
	else:
		_favor_label.text = "ENEMY +%d" % absi(favor)
		_favor_label.add_theme_color_override("font_color", UI.WARNING)


func _on_surrender() -> void:
	if _engine == null or _engine.is_finished:
		return
	_round_active = false
	_event_queue.clear()
	_intermission = 0.0
	_logged_events = _engine.match_log.size()
	_surrender_button.disabled = true
	_engine.surrender()
	_play_log_tail()
	_refresh_cards()
	_update_intensity()
	_finish_match()


func _finish_match() -> void:
	if _resolved:
		return
	_resolved = true
	_round_active = false
	_event_queue.clear()
	_surrender_button.disabled = true
	for speed_id in _speed_buttons:
		_speed_buttons[speed_id].disabled = true
	for tactic_id in _tactic_buttons:
		_tactic_buttons[tactic_id].disabled = true
	_return_button.visible = false
	_update_round_clock()
	var summary: Dictionary = _camp.resolve_match(_engine.result)
	var outcome := str(_engine.result.get("outcome", ""))
	var title := "VICTORY" if bool(_engine.result.get("player_won", false)) else "DEFEAT"
	if outcome == "timeout":
		title = "VICTORY (DECISION)" if bool(_engine.result.get("player_won", false)) else "DEFEAT (DECISION)"
	if outcome == "surrender_spared":
		title = "THUMB UP"
	elif outcome == "surrender_executed":
		title = "THUMB DOWN"
	_banner_title.text = title
	_banner_detail.text = str(summary.get("message", ""))
	_banner.modulate.a = 1.0
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_log.append_text("[color=#d58a72][b]%s[/b] — %s[/color]\n" % [title, str(summary.get("message", ""))])
	_status_label.text = "%s  •  Gold %d  •  Reputation %d  •  %s" % [
		str(summary.get("message", "")),
		_camp.gold,
		_camp.reputation,
		_camp.date_label(_camp.day),
	]
	if bool(summary.get("champion", false)):
		_fx.strike("enemy", true)
		_fx.splatter("enemy")
	_populate_result_overlay(title, summary)
	_result_overlay.visible = true
	_result_return.grab_focus()


func _populate_result_overlay(title: String, summary: Dictionary) -> void:
	var dead: Array = summary.get("dead", [])
	var injuries: Array = summary.get("injuries", [])
	var exp_gains: Array = summary.get("exp_gains", [])
	var lines: Array[String] = [
		"Round %d / %d    Intensity %d" % [
			int(summary.get("rounds", _engine.round_number)),
			CombatEngineScript.MAX_ROUNDS,
			int(summary.get("intensity", 0)),
		],
		"Purse +%dG    Treasury %dG    Reputation %d    %s" % [
			int(summary.get("purse", 0)),
			_camp.gold,
			_camp.reputation,
			_camp.date_label(_camp.day),
		],
	]
	if not str(summary.get("arena_name", "")).is_empty():
		lines.append("Arena: %s" % str(summary.get("arena_name", "")))
	var final_favor := int(_engine.result.get("crowd_favor", 0))
	var favor_text := ("your ludus +%d" % final_favor) if final_favor >= 0 else ("enemy +%d" % absi(final_favor))
	lines.append("Crowd favor: " + favor_text)
	if summary.has("circuit_rank"):
		lines.append("Circuit: rank #%d  /  %s" % [
			int(summary.get("circuit_rank", 1)),
			str(summary.get("circuit_record", "")),
		])
	if dead.is_empty():
		lines.append("All four deployed fighters survived.")
	else:
		lines.append("Fallen: " + UI.join_strings(dead, ", "))
	if injuries.is_empty():
		lines.append("No new injuries.")
	else:
		lines.append("Injuries: " + UI.join_strings(injuries, " / "))
	if not exp_gains.is_empty():
		lines.append("EXP: " + UI.join_strings(exp_gains, "    "))
	if str(summary.get("outcome", "")) == "timeout":
		lines.append("The six-round limit was reached; the decision is based on remaining health.")
	lines.append(str(summary.get("message", "")))
	if not str(summary.get("downtime_event", "")).is_empty():
		lines.append("Overnight: " + str(summary.get("downtime_event", "")))
	if bool(summary.get("champion", false)):
		lines.append("TOURNAMENT CHAMPION — the ludus takes the crown.")
	elif not _camp.pending_match.is_empty():
		lines.append("Next bout: Round %d vs %s" % [
			int(_camp.tournament.get("round", 2)),
			str(_camp.pending_match.get("enemy_name", "Challengers")),
		])
	elif not bool(summary.get("won", false)):
		lines.append("The tournament bracket is over for this ludus.")
	_result_title.text = title
	_result_title.add_theme_color_override("font_color", UI.GOLD if bool(summary.get("won", false)) else UI.WARNING)
	_result_body.text = "\n".join(PackedStringArray(lines))


func _return_to_camp() -> void:
	get_tree().change_scene_to_file(CAMP_SCENE)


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
	box.add_theme_constant_override("separation", 10)
	box.add_child(UI.label("THE GATE IS BARRED", 24, UI.WARNING))
	box.add_child(UI.label(message, 12, UI.MUTED))
	var back := Button.new()
	back.text = "RETURN TO CAMP"
	back.pressed.connect(_return_to_camp)
	UI.style_primary_button(back)
	box.add_child(back)
	padding.add_child(box)
	panel.add_child(padding)
	center.add_child(panel)
