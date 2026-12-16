extends SceneTree

## Verifies the new-campaign setup flow and its campaign bootstrap.

var _failures: int = 0
var root_node: Window


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root_node = root
	var menu = load("res://scenes/start_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	await process_frame
	await _capture("start_menu")
	var version_found := false
	for node in menu.find_children("*", "Label", true, false):
		var label := node as Label
		if label != null and "v0.2.2" in label.text:
			version_found = true
			break
	_expect(version_found, "v0.2.2 version shown")

	var name_edit: LineEdit = null
	for node in menu.find_children("*", "LineEdit", true, false):
		name_edit = node as LineEdit
		if name_edit != null:
			break
	_expect(name_edit != null, "house name input exists")
	if name_edit != null:
		name_edit.text = "Ludus Test"

	var patron := _find_button_prefix("Patron-Backed")
	var veterans := _find_button_prefix("Veterans")
	_expect(patron != null, "patron budget option")
	_expect(veterans != null, "veteran squad option")
	if patron != null:
		patron.pressed.emit()
		await process_frame
	if veterans != null:
		veterans.pressed.emit()
		await process_frame

	var found := _find_button("FOUND THE LUDUS")
	_expect(found != null, "found ludus action")
	if found == null:
		_finish()
		return
	found.pressed.emit()
	await process_frame
	await process_frame
	await process_frame

	var state = root.get_node_or_null("GameState")
	_expect(state != null, "game state available")
	var camp = state.camp if state != null else null
	_expect(camp != null, "campaign bootstrapped")
	if camp != null:
		_expect(camp.house_name == "Ludus Test", "house name reaches campaign")
		_expect(camp.gold == 900, "budget preset reaches campaign")
		_expect(camp.starting_tier == "veterans", "tier preset reaches campaign")
		_expect(camp.get_roster().size() == 8, "eight fighters initialized")
		_expect(camp.lineup.size() == 4, "four starters initialized")
		_expect(camp.get_circuit_standings()[0].get("name", "") == "LUDUS TEST", "house name in standings")
	_finish()


func _find_button(text: String) -> Button:
	for node in root.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and button.is_visible_in_tree() and button.text == text:
			return button
	return null


func _find_button_prefix(prefix: String) -> Button:
	for node in root.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and button.is_visible_in_tree() and button.text.begins_with(prefix):
			return button
	return null


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("START CHECK: FAIL — " + message)


func _capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	var image := root.get_texture().get_image()
	if image != null:
		image.save_png("res://.godot/start_%s.png" % label)


func _finish() -> void:
	if _failures == 0:
		print("START CHECK: PASS")
		quit(0)
	else:
		printerr("START CHECK: %d failure(s)" % _failures)
		quit(1)
