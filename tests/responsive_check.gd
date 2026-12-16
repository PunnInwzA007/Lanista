extends SceneTree

## Responsive check: drives the window through small and wide sizes.

const Store := preload("res://scripts/campaign_saves.gd")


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
		await _capture_rival(camp_scene, "responsive_1024_rival")
		await _capture_dialog(camp_scene, "SETTINGS", "SettingsOverlay", "responsive_1024_settings")
		await _capture_dialog(camp_scene, "MAIN MENU", "QuitToTitle", "responsive_1024_main_menu")
		var handbook := _find_button("HANDBOOK & MEMORIAL")
		if handbook != null:
			handbook.pressed.emit()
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
		await _capture_rival(camp_scene, "responsive_fullscreen_rival")
		await _capture_dialog(camp_scene, "SETTINGS", "SettingsOverlay", "responsive_fullscreen_settings")
		await _capture_dialog(camp_scene, "MAIN MENU", "QuitToTitle", "responsive_fullscreen_main_menu")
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
	var state = root.get_node("GameState")
	var original_store = state.saves
	var directory := "user://responsive-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DisplayServer.get_name() != "headless":
		state.saves = Store.new(directory)
		state.save_slot("slot-1")
		await _capture_load_menu(menu_scene, "responsive_1024_load")
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_size(Vector2i(1920, 1080))
	await process_frame
	await process_frame
	print("RESPONSIVE: wide viewport=%s root=%s" % [str(root.size), str(menu_scene.size)])
	_capture("responsive_1920_start")
	if DisplayServer.get_name() != "headless":
		await _capture_load_menu(menu_scene, "responsive_fullscreen_load")
		state.saves = original_store
		if DirAccess.dir_exists_absolute(directory):
			DirAccess.remove_absolute(directory.path_join("slot-1.json"))
			DirAccess.remove_absolute(directory)
	quit(0)


func _capture_dialog(screen: Control, button_label: String, dialog_name: String, image_label: String) -> void:
	var button := _find_button(button_label)
	if button == null:
		return
	button.pressed.emit()
	await process_frame
	await process_frame
	var dialog := screen.get_node_or_null(dialog_name) as Window
	if dialog != null:
		_capture(image_label)
		dialog.close_requested.emit()
		await process_frame


func _capture_rival(screen: Control, label: String) -> void:
	var schedule := _find_button("SCHEDULE & CIRCUIT")
	if schedule == null:
		return
	schedule.pressed.emit()
	await process_frame
	for button: Button in screen.find_children("*", "Button", true, false):
		if not button.is_visible_in_tree() or not button.has_meta("rival_house_id"):
			continue
		button.pressed.emit()
		await process_frame
		await process_frame
		var inspector := screen.get_node_or_null("RivalInspector") as Window
		if inspector != null:
			_capture(label)
			inspector.close_requested.emit()
			await process_frame
		break


func _capture_load_menu(screen: Control, label: String) -> void:
	var button := screen.find_child("LoadCampaign", true, false) as MenuButton
	if button != null:
		button.show_popup()
		await process_frame
		await process_frame
		_capture(label)
		button.get_popup().hide()
		await process_frame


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
