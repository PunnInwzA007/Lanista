extends Node

## Autoload bridge that keeps one camp alive across camp, scout, and match scenes.

const CampManagerScript := preload("res://scripts/camp_manager.gd")
const CampaignSaves := preload("res://scripts/campaign_saves.gd")

const GameSettings := preload("res://scripts/game_settings.gd")
const TITLE_SCENE := "res://scenes/start_menu.tscn"

var settings := GameSettings.new()
var saves := CampaignSaves.new()
var camp


func _ready() -> void:
	var default_theme := ThemeDB.get_default_theme()
	default_theme.set_font_size("font_size", "TooltipLabel", 9)
	get_window().min_size = Vector2i(960, 540)
	settings.read()
	settings.apply_display(get_window())
	reset_camp(0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		var values := settings.values.duplicate()
		values["display_mode"] = "windowed" if values["display_mode"] == "fullscreen" else "fullscreen"
		update_settings(values)
		get_viewport().set_input_as_handled()


func update_settings(values: Dictionary) -> Error:
	var previous := settings.values
	var result := settings.update(values)
	if result == OK and (previous["display_mode"] != settings.values["display_mode"] or
			previous["resolution"] != settings.values["resolution"]):
		settings.apply_display(get_window())
	return result


func open_settings(parent: Node) -> void:
	var overlay := load("res://scripts/settings_overlay.gd").new() as Window
	overlay.visible = false
	parent.add_child(overlay)
	overlay.popup_centered(Vector2i(560, 315))


func return_to_title() -> Error:
	var result := get_tree().change_scene_to_file(TITLE_SCENE)
	if result == OK:
		camp = null
	return result


func reset_camp(seed_value: int = 0) -> void:
	camp = CampManagerScript.new(seed_value)
	camp.seed_founding_roster(8)


func start_new_campaign(house_name: String, budget_id: String, tier_id: String, seed_value: int = 0) -> bool:
	if not CampManagerScript.HousesData.is_available():
		return false
	camp = CampManagerScript.new(seed_value)
	camp.start_campaign(house_name, budget_id, tier_id)
	return true


func save_slot(slot: String) -> Dictionary:
	if _in_match_scene():
		return {"ok": false, "message": "Save from camp after leaving the arena."}
	return saves.save_slot(slot, camp)


func load_slot(slot: String) -> Dictionary:
	if _in_match_scene():
		return {"ok": false, "message": "Leave the arena before loading a campaign."}
	var result := saves.load_slot(slot)
	if result["ok"]:
		camp = result["camp"]
	return result


func list_slots() -> Array[Dictionary]:
	return saves.list_slots()


func _in_match_scene() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path == "res://scenes/match_3col.tscn"
