extends Control

const CombatEngineScript := preload("res://scripts/combat_engine.gd")
const MatchFxScript := preload("res://scripts/match_fx.gd")
const UI := preload("res://scripts/ui_kit.gd")

const CAMP_SCENE := "res://scenes/camp_screen.tscn"

var _camp
var _engine
var _timer: Timer
var _fx
var _log: RichTextLabel
var _banner: PanelContainer
var _banner_title: Label
var _banner_detail: Label
var _banner_tween: Tween
var _surrender_button: Button
var _return_button: Button
var _intensity_label: Label
var _intensity_bar: ProgressBar
var _stage_label: Label
var _status_label: Label
var _player_cards: Dictionary = {}
var _enemy_cards: Dictionary = {}
var _logged_events: int = 0
var _resolved: bool = false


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
	if not _engine.setup(pending.get("player", []), pending.get("enemy", []), str(pending.get("enemy_name", "Challengers"))):
		_build_fatal("The match could not be assembled.")
		return
	_engine.start()
	_build_ui(pending)
	_play_log_tail()
	_refresh_cards()
	_update_intensity()
	_timer = Timer.new()
	_timer.wait_time = 0.9
	_timer.timeout.connect(_advance_round)
	add_child(_timer)
	_timer.start()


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
	brand.add_child(UI.label("LANISTA  /  THE SAND", 25, UI.GOLD))
	_stage_label = UI.label("%s  /  ROUND %d OF %d" % [
		str(pending.get("tier_name", "Arena")).to_upper(),
		int(pending.get("round", 1)),
		int(pending.get("rounds", 3)),
	], 11, UI.MUTED)
	brand.add_child(_stage_label)
	header.add_child(brand)
	header.add_child(UI.label("VS  " + str(pending.get("enemy_name", "Challengers")).to_upper(), 13, UI.WARNING))
	page.add_child(header)
	page.add_child(UI.divider())

	var arena := HBoxContainer.new()
	arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arena.add_theme_constant_override("separation", 12)
	arena.add_child(_build_team_column("player"))
	arena.add_child(_build_center_column())
	arena.add_child(_build_team_column("enemy"))
	page.add_child(arena)

	_status_label = UI.label("The gate is open.", 11, UI.MUTED)
	page.add_child(_status_label)

	_fx = MatchFxScript.new()
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.z_index = 5
	add_child(_fx)


func _build_team_column(side: String) -> Control:
	var panel := UI.panel(UI.PANEL, UI.BORDER, 12)
	panel.custom_minimum_size = Vector2(286, 0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var padding := UI.padding(12, 10)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	padding.add_child(body)
	panel.add_child(padding)
	var title := "YOUR LUDUS" if side == "player" else "ENEMY LUDUS"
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
	intensity_row.add_child(UI.label("INTENSITY", 11, UI.WARNING))
	_intensity_label = UI.label("10", 16, UI.TEXT)
	intensity_row.add_child(_intensity_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intensity_row.add_child(spacer)
	intensity_row.add_child(UI.label("THE CROWD DEMANDS BLOOD", 9, UI.MUTED))
	body.add_child(intensity_row)

	_intensity_bar = ProgressBar.new()
	_intensity_bar.max_value = 100
	_intensity_bar.value = 10
	_intensity_bar.show_percentage = false
	_intensity_bar.custom_minimum_size = Vector2(0, 7)
	_intensity_bar.add_theme_stylebox_override("background", UI.panel_style(Color("#2a211b"), Color(0, 0, 0, 0), 3, 0))
	_intensity_bar.add_theme_stylebox_override("fill", UI.panel_style(Color("#b24a3d"), Color(0, 0, 0, 0), 3, 0))
	body.add_child(_intensity_bar)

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
	_log.custom_minimum_size = Vector2(0, 210)
	_log.add_theme_font_size_override("normal_font_size", 12)
	_log.add_theme_color_override("default_color", UI.TEXT)
	log_pad.add_child(_log)
	log_panel.add_child(log_pad)
	body.add_child(log_panel)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	_surrender_button = Button.new()
	_surrender_button.text = "SURRENDER"
	_surrender_button.custom_minimum_size = Vector2(150, 40)
	_surrender_button.focus_mode = Control.FOCUS_ALL
	_surrender_button.pressed.connect(_on_surrender)
	UI.style_secondary_button(_surrender_button)
	_surrender_button.add_theme_color_override("font_color", UI.WARNING)
	_surrender_button.add_theme_color_override("font_hover_color", UI.BG)
	actions.add_child(_surrender_button)

	_return_button = Button.new()
	_return_button.text = "RETURN TO CAMP"
	_return_button.custom_minimum_size = Vector2(178, 40)
	_return_button.visible = false
	_return_button.focus_mode = Control.FOCUS_ALL
	_return_button.pressed.connect(_return_to_camp)
	UI.style_primary_button(_return_button)
	actions.add_child(_return_button)
	body.add_child(actions)
	return panel


func _make_fighter_card(entry: Dictionary, side: String) -> Dictionary:
	var panel := UI.panel(UI.CARD, UI.BORDER, 8)
	var padding := UI.padding(10, 7)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	padding.add_child(box)
	panel.add_child(padding)

	var top := HBoxContainer.new()
	var name_label := UI.label(str(entry.get("name", "")), 15, UI.TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	var role_label := UI.label(str(entry.get("role", "")).to_upper(), 9, UI.role_color(str(entry.get("role", ""))))
	top.add_child(role_label)
	box.add_child(top)

	var meta_label := UI.label("%s  /  %s" % [
		str(entry.get("position", "")).to_upper(),
		"ALIVE" if bool(entry.get("alive", true)) else "FALLEN",
	], 9, UI.MUTED)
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

	return {"panel": panel, "hp_bar": hp_bar, "hp_label": hp_label, "meta": meta_label}


func _advance_round() -> void:
	if _engine == null or _engine.is_finished:
		return
	_engine.advance_round()
	_play_log_tail()
	_refresh_cards()
	_update_intensity()
	if _engine.is_finished:
		_finish_match()


func _play_log_tail() -> void:
	while _logged_events < _engine.match_log.size():
		_play_event(_engine.match_log[_logged_events])
		_logged_events += 1


func _play_event(event: Dictionary) -> void:
	var tone := str(event.get("tone", "normal"))
	var text := str(event.get("text", ""))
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
	elif tone in ["hit", "crit"]:
		_fx.strike(str(event.get("target_side", "enemy")), tone == "crit")
	_log.append_text("[color=#%s]%s[/color]\n" % [color.to_html(false), text])


func _show_highlight(event: Dictionary) -> void:
	if _banner == null:
		return
	_banner_title.text = str(event.get("title", "BIG MOMENT")).to_upper()
	_banner_detail.text = str(event.get("text", ""))
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner.modulate.a = 1.0
	_banner_tween = create_tween()
	_banner_tween.tween_interval(1.8)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.5)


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
		card["meta"].text = "%s  /  %s" % [
			str(entry.get("position", "")).to_upper(),
			"ALIVE" if alive else "FALLEN",
		]
		card["panel"].modulate = Color(1, 1, 1, 1) if alive else Color(0.55, 0.5, 0.48, 0.8)
		var fill := UI.SUCCESS if side == "player" else UI.WARNING
		if float(hp) / max_hp <= 0.3:
			fill = Color("#d94935")
		bar.add_theme_stylebox_override("fill", UI.panel_style(fill, Color(0, 0, 0, 0), 3, 0))


func _update_intensity() -> void:
	var value: int = _engine.get_intensity()
	_intensity_label.text = str(value)
	_intensity_bar.value = value


func _on_surrender() -> void:
	if _engine == null or _engine.is_finished:
		return
	if _timer != null:
		_timer.stop()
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
	if _timer != null:
		_timer.stop()
	_surrender_button.disabled = true
	_return_button.visible = true
	var summary: Dictionary = _camp.resolve_match(_engine.result)
	var title := "VICTORY" if bool(_engine.result.get("player_won", false)) else "DEFEAT"
	if str(_engine.result.get("outcome", "")) == "surrender_spared":
		title = "THUMB UP"
	elif str(_engine.result.get("outcome", "")) == "surrender_executed":
		title = "THUMB DOWN"
	_banner_title.text = title
	_banner_detail.text = str(summary.get("message", ""))
	_banner.modulate.a = 1.0
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_log.append_text("[color=#d58a72][b]%s[/b] — %s[/color]\n" % [title, str(summary.get("message", ""))])
	_status_label.text = "%s  •  Gold %d  •  Reputation %d  •  Day %d" % [
		str(summary.get("message", "")),
		_camp.gold,
		_camp.reputation,
		_camp.day,
	]
	if bool(summary.get("champion", false)):
		_fx.strike("enemy", true)
		_fx.splatter("enemy")
	_return_button.grab_focus()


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
