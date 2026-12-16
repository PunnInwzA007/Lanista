class_name LanistaUI
extends RefCounted

## Shared visual primitives for Lanista's Phase 1 test surfaces.

const BG := Color("#14100d")
const PANEL := Color("#211b17")
const CARD := Color("#261f1a")
const CARD_INNER := Color("#1b1612")
const BORDER := Color("#3a3028")
const GOLD := Color("#d3b16b")
const GOLD_BRIGHT := Color("#e8cf8f")
const TEXT := Color("#ede4d6")
const MUTED := Color("#a99985")
const DIM := Color("#786b5b")
const SUCCESS := Color("#9dbb85")
const WARNING := Color("#d58a72")
const ROLE_COLORS := {
	"Iron Wall": Color("#8fb3c4"),
	"Reaper": Color("#cf7a5e"),
	"Viper": Color("#9cba7d"),
	"Harrier": Color("#d6b36b"),
}


static func panel(bg: Color, border: Color, radius: int, border_width: int = 1) -> PanelContainer:
	var node := PanelContainer.new()
	node.add_theme_stylebox_override("panel", panel_style(bg, border, radius, border_width))
	return node


static func panel_style(bg: Color, border: Color, radius: int, border_width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.border_width_left = border_width
	style.border_width_top = border_width
	style.border_width_right = border_width
	style.border_width_bottom = border_width
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_right = radius
	style.corner_radius_bottom_left = radius
	return style


static func padding(horizontal: int, vertical: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", horizontal)
	margin.add_theme_constant_override("margin_right", horizontal)
	margin.add_theme_constant_override("margin_top", vertical)
	margin.add_theme_constant_override("margin_bottom", vertical)
	return margin


static func label(text: String, font_size: int, color: Color) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	return node


static func divider() -> ColorRect:
	var line := ColorRect.new()
	line.color = BORDER
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


static func swatch(color: Color) -> ColorRect:
	var node := ColorRect.new()
	node.color = color
	node.custom_minimum_size = Vector2(10, 10)
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func role_color(role_name: String) -> Color:
	return ROLE_COLORS.get(role_name, GOLD)


static func join_strings(values: Array, separator: String) -> String:
	var parts := PackedStringArray()
	for value in values:
		parts.append(str(value))
	return separator.join(parts)


static func clear_children(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


static func style_scrollbar(bar: VScrollBar) -> void:
	bar.custom_minimum_size = Vector2(8, 0)
	bar.add_theme_stylebox_override("scroll", panel_style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 4, 0))
	bar.add_theme_stylebox_override("scroll_focus", panel_style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 4, 0))
	bar.add_theme_stylebox_override("grabber", panel_style(Color("#5c4c3b"), Color("#5c4c3b"), 4, 0))
	bar.add_theme_stylebox_override("grabber_highlight", panel_style(Color("#6b5a46"), Color("#6b5a46"), 4, 0))
	bar.add_theme_stylebox_override("grabber_pressed", panel_style(GOLD, GOLD, 4, 0))


static func style_region_button(button: Button) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal := panel_style(CARD_INNER, BORDER, 7, 1)
	var hover := panel_style(Color("#30271f"), GOLD.darkened(0.35), 7, 1)
	var pressed := panel_style(Color("#3a2e21"), GOLD, 7, 1)
	var focus := panel_style(Color(0, 0, 0, 0), GOLD_BRIGHT, 7, 1)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("disabled", normal)
	button.add_theme_color_override("font_color", MUTED)
	button.add_theme_color_override("font_hover_color", TEXT)
	button.add_theme_color_override("font_pressed_color", GOLD_BRIGHT)
	button.add_theme_color_override("font_focus_color", TEXT)
	button.add_theme_color_override("font_disabled_color", Color("#6e6254"))
	button.add_theme_font_size_override("font_size", 13)


static func style_primary_button(button: Button) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal := panel_style(GOLD, GOLD_BRIGHT, 7, 1)
	var hover := panel_style(GOLD_BRIGHT, GOLD_BRIGHT, 7, 1)
	var pressed := panel_style(GOLD.darkened(0.2), GOLD, 7, 1)
	var focus := panel_style(GOLD, TEXT, 7, 2)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("disabled", panel_style(Color("#5b5348"), BORDER, 7, 1))
	button.add_theme_color_override("font_color", BG)
	button.add_theme_color_override("font_hover_color", BG)
	button.add_theme_color_override("font_pressed_color", BG)
	button.add_theme_color_override("font_focus_color", BG)
	button.add_theme_color_override("font_disabled_color", Color("#918778"))
	button.add_theme_font_size_override("font_size", 14)


static func style_secondary_button(button: Button) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal := panel_style(Color(0, 0, 0, 0), GOLD.darkened(0.2), 7, 1)
	var hover := panel_style(GOLD, GOLD_BRIGHT, 7, 1)
	var pressed := panel_style(GOLD.darkened(0.25), GOLD, 7, 1)
	var focus := panel_style(Color(0, 0, 0, 0), GOLD_BRIGHT, 7, 2)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", GOLD)
	button.add_theme_color_override("font_hover_color", BG)
	button.add_theme_color_override("font_pressed_color", BG)
	button.add_theme_color_override("font_focus_color", GOLD_BRIGHT)
	button.add_theme_font_size_override("font_size", 12)

static func style_header_action(button: Button, emphasized: bool = false) -> void:
	button.flat = false
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size.y = 30
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_ALL
	var outline := Color("#826a43") if emphasized else BORDER
	var states := {
		"normal": panel_style(CARD, outline, 5),
		"hover": panel_style(Color("#392c20"), GOLD, 5),
		"pressed": panel_style(Color("#493823"), GOLD, 5),
		"disabled": panel_style(CARD_INNER, BORDER, 5),
	}
	states["hover_pressed"] = states["pressed"]
	for state in states:
		var frame: StyleBoxFlat = states[state]
		frame.content_margin_left = 11
		frame.content_margin_right = 11
		frame.content_margin_top = 5
		frame.content_margin_bottom = 5
		button.add_theme_stylebox_override(state, frame)
	var focus := panel_style(Color.TRANSPARENT, GOLD_BRIGHT, 5, 2)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", GOLD_BRIGHT if emphasized else TEXT)
	button.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	button.add_theme_color_override("font_pressed_color", GOLD_BRIGHT)
	button.add_theme_color_override("font_focus_color", GOLD_BRIGHT)
	button.add_theme_color_override("font_disabled_color", DIM)
