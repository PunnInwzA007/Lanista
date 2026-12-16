extends SceneTree

## Responsive check: drives the window through small and wide sizes.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1024, 600))
	await process_frame
	await process_frame
	var camp_scene = load("res://scenes/camp_screen.tscn").instantiate()
	root.add_child(camp_scene)
	current_scene = camp_scene
	await process_frame
	await process_frame
	print("RESPONSIVE: small viewport=%s root=%s" % [str(root.size), str(camp_scene.size)])
	_capture("responsive_1024")
	for section_label in ["SQUAD", "TACTICS", "TRAINING & MEDICAL", "SCOUTING & TRANSFERS", "SCHEDULE & CIRCUIT", "HANDBOOK & MEMORIAL"]:
		var button = _find_button(section_label)
		if button != null:
			button.pressed.emit()
			await process_frame
			await process_frame
			_capture("responsive_1024_" + section_label.to_lower().replace(" ", "_").replace("&", "and"))
	if DisplayServer.get_name() != "headless":
		var factions := _find_button("FACTIONS & REGIONS")
		if factions != null:
			factions.pressed.emit()
			await process_frame
			await process_frame
			_capture("responsive_1024_factions")
			var directory := camp_scene.get_node_or_null("FactionDirectory") as Window
			if directory != null:
				directory.close_requested.emit()
				await process_frame
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		await process_frame
		await process_frame
		print("RESPONSIVE: fullscreen viewport=%s root=%s" % [root.size, camp_scene.size])
		_capture("responsive_fullscreen_camp")
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1024, 600))
		await process_frame
	camp_scene.queue_free()
	await process_frame
	var menu_scene = load("res://scenes/start_menu.tscn").instantiate()
	root.add_child(menu_scene)
	current_scene = menu_scene
	await process_frame
	await process_frame
	_capture("responsive_1024_start")
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await process_frame
	await process_frame
	print("RESPONSIVE: wide viewport=%s root=%s" % [str(root.size), str(menu_scene.size)])
	_capture("responsive_1920_start")
	quit(0)


func _find_button(text: String) -> Button:
	for node in root.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and button.is_visible_in_tree() and button.text == text:
			return button
	return null


func _capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var texture := root.get_texture()
	if texture == null:
		return
	var image := texture.get_image()
	if image != null:
		image.save_png(ProjectSettings.globalize_path("res://.godot/ui_%s.png" % label))
