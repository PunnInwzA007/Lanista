extends SceneTree

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var camp_scene = load("res://scenes/camp_screen.tscn").instantiate()
	root.add_child(camp_scene)
	current_scene = camp_scene
	await process_frame
	await process_frame
	await _capture("camp_main")
	var game_state = root.get_node_or_null("GameState")
	_expect(game_state != null, "GameState autoload")
	if game_state == null:
		quit(1)
		return
	var camp = game_state.camp
	_expect(camp.selected_region() == "rome", "camp starts on Rome")

	var britain := _find_button("Britain")
	_expect(britain != null, "Britain button")
	if britain != null:
		britain.pressed.emit()
		await process_frame
	_expect(camp.selected_region() == "britain", "region selection updates manager")
	_expect(str(camp_scene.get("_region_label").text) == "Britain", "region label updates")
	_expect(str(camp_scene.get("_scout_button").text) == "SCOUT BRITAIN", "scout button updates")

	var scout := _find_button_prefix("SCOUT")
	_expect(scout != null, "scout button exists")
	if scout != null:
		scout.pressed.emit()
		await process_frame
	_expect(camp.get_recruits().size() == 3, "scouts generate three reports")
	await _capture("camp_scouted")

	var entry: Dictionary = camp.enter_tournament(0)
	_expect(bool(entry.get("ok", false)), "tournament entry")
	_expect(not camp.pending_match.is_empty(), "pending match set")
	current_scene = null
	camp_scene.queue_free()
	await process_frame

	var match_scene = load("res://scenes/match_3col.tscn").instantiate()
	root.add_child(match_scene)
	current_scene = match_scene
	await process_frame
	await process_frame
	await _capture("match_start")
	var engine = match_scene.get("_engine")
	_expect(engine != null, "engine exists")
	if engine != null:
		for _round in 5:
			if engine.is_finished:
				break
			match_scene._advance_round()
			await process_frame
		await _capture("match_mid")
		var guard := 0
		while not engine.is_finished and guard < 40:
			match_scene._advance_round()
			guard += 1
		await process_frame
		_expect(engine.is_finished, "match finished")
		_expect(camp.match_history.size() == 1, "camp resolved match")
		await _capture("match_end")
		var return_button := _find_button("RETURN TO CAMP")
		_expect(return_button != null, "return button exists")
		if return_button != null:
			return_button.pressed.emit()
			await process_frame
			await process_frame
			await process_frame
			_expect(current_scene != null and current_scene.name == "CampScreen", "return transitions to camp")
			await _capture("camp_returned")
		if current_scene != null:
			current_scene.queue_free()
			current_scene = null
			await process_frame
		game_state.reset_camp(777)
		var surrender_camp = game_state.camp
		var surrender_entry: Dictionary = surrender_camp.enter_tournament(0)
		_expect(bool(surrender_entry.get("ok", false)), "surrender tournament setup")
		var surrender_scene = load("res://scenes/match_3col.tscn").instantiate()
		root.add_child(surrender_scene)
		current_scene = surrender_scene
		await process_frame
		await process_frame
		var surrender_button := _find_button("SURRENDER")
		_expect(surrender_button != null, "surrender button exists")
		if surrender_button != null:
			surrender_button.pressed.emit()
			await process_frame
			var surrender_engine = surrender_scene.get("_engine")
			_expect(surrender_engine != null and bool(surrender_engine.result.get("surrender", false)), "surrender resolves")
			_expect(str(surrender_engine.result.get("thumb", "")) in ["up", "down"], "thumb roll produced")
			_expect(surrender_camp.match_history.size() == 1, "surrender applied to camp")
			await _capture("match_surrender")
	if _failures.is_empty():
		print("UI CHECK: PASS")
		quit(0)
	else:
		for failure in _failures:
			printerr("UI CHECK: FAIL - " + failure)
		quit(1)


func _capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	var texture := root.get_texture()
	if texture == null:
		return
	var image := texture.get_image()
	if image == null:
		return
	image.save_png(ProjectSettings.globalize_path("res://.godot/ui_%s.png" % label))


func _find_button(text: String) -> Button:
	for node in root.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and button.text == text:
			return button
	return null


func _find_button_prefix(prefix: String) -> Button:
	for node in root.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and button.text.begins_with(prefix):
			return button
	return null


func _expect(condition: bool, what: String) -> void:
	if not condition:
		_failures.append(what)
