extends PanelContainer

const UI := preload("res://scripts/ui_kit.gd")

var _entry: Dictionary
var _date: String
var _next_step: Dictionary
var _navigate: Callable
var _body: VBoxContainer


func _init(entry: Dictionary, date: String, next_step: Dictionary, navigate: Callable) -> void:
	name = "BoutDebriefCard"
	set_meta("bout_id", entry["bout_id"])
	_entry = entry
	_date = date
	_next_step = next_step
	_navigate = navigate


func _ready() -> void:
	add_theme_stylebox_override("panel", UI.panel_style(UI.CARD, UI.BORDER, 6))
	var padding := UI.padding(12, 9)
	add_child(padding)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 4)
	padding.add_child(_body)

	var report: Dictionary = _entry["debrief"]
	var outcome := "Victory" if _entry["won"] else "Defeat"
	if str(report["outcome"]).begins_with("surrender"):
		outcome = "Defeat by surrender"
	elif report["outcome"] == "timeout":
		outcome += " on points"
	_add_line("%s vs %s" % [outcome, _entry["enemy"]], 14, UI.SUCCESS if _entry["won"] else UI.WARNING)
	var context := _date
	if not str(report["arena"]).is_empty():
		context += "  ·  %s" % report["arena"]
	_add_line(context, 10, UI.MUTED)
	var reward := "Purse %dG  ·  %d circuit points" % [_entry["purse"], report["circuit_points"]]
	if report["circuit_rank"] > 0:
		reward += "  ·  Rank #%d" % report["circuit_rank"]
	_add_line(reward, 10, UI.GOLD)

	if not report["moments"].is_empty():
		_add_line("KEY MOMENTS", 10, UI.GOLD)
		for moment in report["moments"]:
			var prefix := "Round %d  ·  " % moment["round"] if moment["round"] > 0 else ""
			_add_line(prefix + moment["text"], 10, UI.TEXT)
	_add_names("Your fallen", _entry["deaths"])
	_add_names("Your injuries", report["injuries"])
	_add_names("Rival fallen", report["rival_fallen"])
	_add_names("Rival recruits", report["rival_recruits"])

	_body.add_child(UI.divider())
	_add_line(_next_step["message"], 10, UI.TEXT)
	var action := Button.new()
	action.text = _next_step["label"]
	action.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	UI.style_header_action(action)
	action.pressed.connect(_navigate.bind(_next_step["section"]))
	_body.add_child(action)


func _add_names(label: String, names: Array) -> void:
	if not names.is_empty():
		_add_line("%s  ·  %s" % [label, ", ".join(names)], 10, UI.MUTED)


func _add_line(message: String, font_size: int, color: Color) -> void:
	var label := UI.label(message, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(label)
