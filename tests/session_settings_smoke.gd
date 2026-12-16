extends SceneTree

const Settings := preload("res://scripts/game_settings.gd")
const Saves := preload("res://scripts/campaign_saves.gd")
const TITLE := "res://scenes/start_menu.tscn"
const CAMP := "res://scenes/camp_screen.tscn"
const MATCH := "res://scenes/match_3col.tscn"

var _directory := "user://session-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var state = root.get_node("GameState")
	DirAccess.make_dir_recursive_absolute(_directory)
	var settings_path := _directory.path_join("settings.json")
	var file := FileAccess.open(settings_path, FileAccess.WRITE)
	file.store_string("{ broken")
	file.close()
	state.settings = Settings.new(settings_path)
	state.settings.read()
	state.saves = Saves.new(_directory.path_join("saves"))
	_expect(state.settings.values == Settings.DEFAULTS, "invalid settings fall back to defaults")

	change_scene_to_file(TITLE)
	await process_frame
	await process_frame
	var settings_button := _button(current_scene, "SETTINGS")
	_expect(settings_button != null, "title exposes settings")
	if settings_button == null:
		_finish()
		return
	settings_button.pressed.emit()
	await process_frame
	var overlay := current_scene.get_node_or_null("SettingsOverlay") as Window
	_expect(overlay != null and overlay.visible, "settings overlay opens")
	if overlay == null:
		_finish()
		return
	var mode := overlay.find_child("display_mode", true, false) as OptionButton
	var resolution := overlay.find_child("resolution", true, false) as OptionButton
	var speed := overlay.find_child("combat_speed", true, false) as OptionButton
	_expect(resolution.disabled, "resolution is disabled in fullscreen")
	mode.item_selected.emit(0)
	_expect(not resolution.disabled, "windowed mode enables resolution")
	resolution.item_selected.emit(0)
	speed.item_selected.emit(1)
	var reread := Settings.new(settings_path)
	reread.read()
	_expect(reread.values == {"display_mode": "windowed", "resolution": "1024x600", "combat_speed": "fast"},
		"settings persist immediately and reload independently of campaigns")
	if DisplayServer.get_name() != "headless":
		await process_frame
		await process_frame
		_expect(root.mode == Window.MODE_WINDOWED and root.size == Vector2i(1024, 600), "display settings apply immediately")
	var folder_path := overlay.find_child("SavesPath", true, false) as Label
	_expect(folder_path.text == ProjectSettings.globalize_path("user://saves"), "settings shows the actual saves path")
	_button(overlay, "RESET SETTINGS TO DEFAULT").pressed.emit()
	reread.read()
	_expect(reread.values == Settings.DEFAULTS and resolution.disabled, "reset persists and refreshes controls")
	_button(overlay, "CLOSE").pressed.emit()
	await process_frame

	_expect(state.start_new_campaign("Session House", "standard", "rookies", 811), "start campaign")
	var original: CampManager = state.camp
	change_scene_to_file(CAMP)
	await process_frame
	await process_frame
	_button(current_scene, "SETTINGS").pressed.emit()
	await process_frame
	overlay = current_scene.get_node_or_null("SettingsOverlay") as Window
	_expect(overlay != null and overlay.visible, "camp exposes settings")
	if overlay != null:
		overlay.close_requested.emit()
	await process_frame
	var quit_dialog := await _open_quit()
	if quit_dialog == null:
		_finish()
		return
	_button(quit_dialog, "CANCEL").pressed.emit()
	await process_frame
	_expect(state.camp == original and current_scene.get_node_or_null("QuitToTitle") == null, "cancel preserves the camp and frees the dialog")

	quit_dialog = await _open_quit()
	var slots := _button(quit_dialog, "SAVE & QUIT TO MENU") as MenuButton
	slots.show_popup()
	await process_frame
	_expect(slots.get_popup().item_count == 3, "save and quit opens the three-slot picker")
	slots.get_popup().hide()
	slots.get_popup().id_pressed.emit(0)
	await process_frame
	await process_frame
	_expect(state.camp == null and current_scene.scene_file_path == TITLE and state.saves.has_slot("slot-1"),
		"save and quit clears the session and preserves the selected slot")

	var load_menu := _button(current_scene, "LOAD CAMPAIGN") as MenuButton
	load_menu.about_to_popup.emit()
	load_menu.get_popup().id_pressed.emit(0)
	await process_frame
	await process_frame
	_expect(state.camp != original and state.camp.house_name == "Session House", "load after returning to title")
	state.camp.house_name = "Unsaved"
	quit_dialog = await _open_quit()
	_button(quit_dialog, "QUIT WITHOUT SAVING").pressed.emit()
	await process_frame
	await process_frame
	_expect(current_scene.scene_file_path == TITLE and state.camp == null, "discard returns to title and clears the session")
	_expect(state.saves.load_slot("slot-1")["camp"].house_name == "Session House", "discard preserves the earlier save")

	for pace in ["normal", "fast", "instant"]:
		var values := Settings.DEFAULTS.duplicate()
		values["combat_speed"] = pace
		state.update_settings(values)
		state.start_new_campaign("Playback", "standard", "rookies", 311)
		_expect(state.camp.enter_tournament(0)["ok"], "prepare bout")
		change_scene_to_file(MATCH)
		await process_frame
		await process_frame
		if pace == "instant":
			_expect(current_scene.get("_resolved") and state.camp.match_history.size() == 1, "Instant resolves a bout once and displays the result")
		else:
			_expect(current_scene.get("_pace") == (5.0 if pace == "fast" else 1.0)
				and not current_scene.get("_resolved"), "%s sets the starting playback pace" % pace)
	_finish()


func _open_quit() -> Window:
	_button(current_scene, "MAIN MENU").pressed.emit()
	await process_frame
	var dialog := current_scene.get_node_or_null("QuitToTitle") as Window
	_expect(dialog != null and dialog.visible, "Main Menu opens its confirmation")
	return dialog


func _button(parent: Node, label: String) -> Button:
	for button: Button in parent.find_children("*", "Button", true, false):
		if button.text == label:
			return button
	return null


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)


func _finish() -> void:
	for name in [_directory.path_join("saves/slot-1.json"), _directory.path_join("settings.json")]:
		if FileAccess.file_exists(name):
			DirAccess.remove_absolute(name)
	if DirAccess.dir_exists_absolute(_directory.path_join("saves")):
		DirAccess.remove_absolute(_directory.path_join("saves"))
	DirAccess.remove_absolute(_directory)
	print("SESSION SETTINGS CHECK: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(int(_failures > 0))
