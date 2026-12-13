extends SceneTree

## Verifies the manual EXP upgrade popup reaches the camp manager.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var camp_scene = load("res://scenes/camp_screen.tscn").instantiate()
	root.add_child(camp_scene)
	current_scene = camp_scene
	await process_frame
	await process_frame
	var state = root.get_node_or_null("GameState")
	if state == null or state.camp == null:
		printerr("UPGRADE UI CHECK: FAIL no camp")
		quit(1)
		return
	var camp = state.camp
	var fighter = camp.get_roster()[0]
	fighter.gain_exp(250)
	camp.state_changed.emit()
	await process_frame
	await process_frame
	var upgrade_button: Button = null
	for node in camp_scene.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and button.text.begins_with("UP +"):
			upgrade_button = button
			break
	if upgrade_button == null:
		printerr("UPGRADE UI CHECK: FAIL no upgrade button")
		quit(1)
		return
	upgrade_button.pressed.emit()
	await process_frame
	var popup = camp_scene.get("_upgrade_popup")
	if popup == null or not popup.visible:
		printerr("UPGRADE UI CHECK: FAIL popup not visible")
		quit(1)
		return
	var points_before: int = fighter.upgrade_points
	var choice: Button = null
	for node in popup.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and button.text.begins_with("STR "):
			choice = button
			break
	if choice == null:
		printerr("UPGRADE UI CHECK: FAIL no stat choice")
		quit(1)
		return
	choice.pressed.emit()
	await process_frame
	if fighter.upgrade_points != points_before - 1:
		printerr("UPGRADE UI CHECK: FAIL point not spent")
		quit(1)
		return
	print("UPGRADE UI CHECK: PASS")
	quit(0)
