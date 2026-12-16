extends SceneTree

const Store := preload("res://scripts/campaign_saves.gd")
const Snapshot := preload("res://scripts/campaign_snapshot.gd")
const START_MENU := "res://scenes/start_menu.tscn"
const CAMP_SCREEN := "res://scenes/camp_screen.tscn"

var _failures := 0
var _directory := "user://load-inspector-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var state = root.get_node("GameState")
	var store := Store.new(_directory)
	state.saves = store
	state.start_new_campaign("Ludus Inspectus", "standard", "seasoned", 8742)
	var expected: CampManager = state.camp
	expected.advance_day()
	for resolution in [Vector2i(1024, 600), Vector2i(1920, 1080)]:
		await _check_menu_geometry(resolution)
	var menu := load(START_MENU).instantiate() as Control
	root.add_child(menu)
	current_scene = menu
	await process_frame
	var load_button := menu.find_child("LoadCampaign", true, false) as MenuButton
	_expect(load_button != null, "Load Campaign is in the Start Menu")
	if load_button == null:
		_finish()
		return
	load_button.show_popup()
	await process_frame
	var popup := load_button.get_popup()
	_expect(popup.visible and popup.item_count == 1 and popup.is_item_disabled(0), "empty disk shows a disabled empty state in the open picker")
	popup.hide()
	await process_frame

	_expect(state.save_slot("slot-2")["ok"], "write a valid load fixture")
	var file := FileAccess.open(_directory.path_join("slot-1.json"), FileAccess.WRITE)
	if file == null:
		_expect(false, "write a corrupt load fixture")
		_finish()
		return
	file.store_string("{ broken")
	file.close()
	load_button.show_popup()
	await process_frame
	_expect(popup.visible and popup.item_count == 3, "picker stays open with three named rows")
	_expect("Unreadable" in popup.get_item_text(0) and popup.is_item_disabled(0), "corrupt slot is identified and disabled")
	_expect("Ludus Inspectus · Day 2" in popup.get_item_text(1) and not popup.is_item_disabled(1), "valid slot identifies house and campaign day")
	_expect("Empty" in popup.get_item_text(2) and popup.is_item_disabled(2), "unused slot is clearly labeled and disabled")
	popup.id_pressed.emit(0)
	popup.id_pressed.emit(2)
	_expect(state.camp == expected and current_scene == menu, "invalid selections leave the campaign and screen intact")
	popup.hide()
	popup.id_pressed.emit(1)
	await process_frame
	await process_frame
	_expect(state.camp != expected and state.camp.house_name == expected.house_name and state.camp.day == 2, "a valid selection restores the campaign")
	_expect(current_scene != null and current_scene.scene_file_path == CAMP_SCREEN, "load opens the camp")
	if current_scene != null and current_scene.scene_file_path == CAMP_SCREEN:
		await _check_inspector(current_scene, state.camp)
	_finish()


func _check_menu_geometry(resolution: Vector2i) -> void:
	var viewport := SubViewport.new()
	viewport.size = resolution
	root.add_child(viewport)
	var menu := load(START_MENU).instantiate() as Control
	viewport.add_child(menu)
	await process_frame
	await process_frame
	var row := menu.find_child("StartMenuActions", true, false) as HBoxContainer
	var load_button := menu.find_child("LoadCampaign", true, false) as Button
	var primary := _find_button(menu, "FOUND THE LUDUS")
	var quit_button := _find_button(menu, "QUIT")
	_expect(menu.size == Vector2(resolution), "title menu sized to %s" % resolution)
	_expect(row != null and load_button != null and primary != null and quit_button != null, "all title actions exist")
	if row != null and load_button != null and primary != null and quit_button != null:
		var load_rect := load_button.get_global_rect()
		var quit_rect := quit_button.get_global_rect()
		_expect(menu.get_global_rect().encloses(row.get_global_rect()), "action row stays within the menu")
		_expect(load_rect.position.x == primary.get_global_rect().position.x
			and quit_rect.end.x == primary.get_global_rect().end.x, "secondary actions share primary edges")
		_expect(load_rect.end.x < quit_rect.position.x and load_rect.position.y == quit_rect.position.y
			and load_rect.size.y == quit_rect.size.y, "secondary actions align without overlap")
		_expect(load_rect.size.x > quit_rect.size.x and load_rect.size.y < primary.size.y, "load is secondary to founding and more prominent than Quit")
		var frame := load_button.get_theme_stylebox("normal")
		var font := load_button.get_theme_font("font")
		var font_size := load_button.get_theme_font_size("font_size")
		var text_size := font.get_string_size(load_button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		_expect(load_rect.size.x >= text_size.x + frame.get_minimum_size().x
			and load_rect.size.y >= font.get_height(font_size) + frame.get_minimum_size().y, "label and padding fit")
		_expect(not load_button.flat and load_button.focus_mode == Control.FOCUS_ALL, "load button has a visible surface and keyboard focus")
		for style in ["normal", "hover", "pressed", "disabled", "focus"]:
			_expect(load_button.has_theme_stylebox_override(style), "load action defines %s style" % style)
	viewport.queue_free()
	await process_frame


func _check_inspector(screen: Control, camp: CampManager) -> void:
	var schedule := _find_button(screen, "SCHEDULE & CIRCUIT")
	_expect(schedule != null, "schedule navigation exists")
	if schedule == null:
		return
	schedule.pressed.emit()
	await process_frame
	var rows: Array[Button] = []
	for control in screen.find_children("*", "Button", true, false):
		if control.is_visible_in_tree() and control.has_meta("rival_house_id"):
			rows.append(control)
	_expect(rows.size() == camp.rival_houses.size(), "each rival has an inspectable row")
	if rows.is_empty():
		return
	var before := JSON.stringify(Snapshot.encode(camp))
	for button in rows:
		_expect(button.has_theme_stylebox_override("hover") and button.focus_mode == Control.FOCUS_ALL, "rival row supports hover and keyboard focus")
		button.pressed.emit()
		await process_frame
		await process_frame
		var window := screen.get_node_or_null("RivalInspector") as Window
		_expect(window != null and window.visible, "standings row opens dedicated inspector")
		if window == null:
			continue
		var house := camp.get_rival_house(button.get_meta("rival_house_id"))
		var squad := window.find_child("RivalSquad", true, false) as Control
		var formation := window.find_child("RivalFormation", true, false) as Control
		_expect(window.title == house["name"] and squad != null and formation != null, "inspector matches the selected house")
		if squad != null and formation != null:
			_check_house_details(window, squad, formation, house)
		window.close_requested.emit()
		await process_frame
	_expect(JSON.stringify(Snapshot.encode(camp)) == before, "inspecting standings does not change campaign state")


func _check_house_details(window: Window, squad: Control, formation: Control, house: Dictionary) -> void:
	var columns := window.find_child("InspectorContent", true, false) as Control
	var scroll := window.find_child("InspectorScroll", true, false) as ScrollContainer
	_expect(squad.get_global_rect().end.x < formation.get_global_rect().position.x, "squad and formation do not overlap")
	_expect(columns.size.x <= scroll.size.x, "rival content stays within inspector width")
	_expect(squad.size.y <= scroll.size.y or scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page, "overflowing squad content remains reachable by scrolling")
	var squad_text := _labels(squad)
	_expect("STARTERS" in squad_text and "RESERVES" in squad_text, "squad groups starters and reserves")
	var roster: Array = house["roster"]
	for row in roster:
		var fighter_name := "%s %s" % [row["first_name"], row["last_name"]]
		_expect(fighter_name in squad_text and row["role"] in squad_text and row["tactical_role"] in squad_text, "squad includes fighter name and roles")
	for text in ["/5 affinity", "STR", "AGI", "VIT", "SKL", "MOR", "Available", "fatigue", "No injuries"]:
		_expect(text in squad_text, "squad shows " + text)
	var slot_count := 0
	var occupied := 0
	for panel in formation.find_children("*", "PanelContainer", true, false):
		var slot: String = panel.get_meta("tactical_slot", "")
		if slot.is_empty():
			continue
		slot_count += 1
		for label: Label in panel.find_children("*", "Label", true, false):
			_expect(panel.get_global_rect().encloses(label.get_global_rect()), "slot text stays within its cell")
		if panel.has_meta("fighter_id"):
			occupied += 1
			var matches := roster.filter(func(row): return row["id"] == panel.get_meta("fighter_id"))
			_expect(matches.size() == 1 and matches[0]["tactical_slot"] == slot
				and matches[0]["tactical_role"] in _labels(panel), "starter is shown in the matching slot with the correct role")
	_expect(slot_count == 9 and occupied == 4, "3×3 formation shows four starters")
	var formation_text := _labels(formation)
	for text in ["Frontline", "Midfield", "Backline", "LEFT", "CENTER", "RIGHT"]:
		_expect(text in formation_text, "formation labels " + text)


func _labels(parent: Control) -> String:
	var lines := PackedStringArray()
	for label: Label in parent.find_children("*", "Label", true, false):
		lines.append(label.text)
	return "\n".join(lines)


func _find_button(parent: Control, label: String) -> Button:
	for button: Button in parent.find_children("*", "Button", true, false):
		if button.text == label:
			return button
	return null


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)


func _finish() -> void:
	if DirAccess.dir_exists_absolute(_directory):
		for filename in DirAccess.get_files_at(_directory):
			DirAccess.remove_absolute(_directory.path_join(filename))
		DirAccess.remove_absolute(_directory)
	print("LOAD & INSPECT CHECK: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(int(_failures > 0))
