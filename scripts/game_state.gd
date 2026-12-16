extends Node

## Autoload bridge that keeps one camp alive across camp, scout, and match scenes.

const CampManagerScript := preload("res://scripts/camp_manager.gd")
const CampaignSaves := preload("res://scripts/campaign_saves.gd")

var saves := CampaignSaves.new()
var camp


func _ready() -> void:
	var default_theme := ThemeDB.get_default_theme()
	default_theme.set_font_size("font_size", "TooltipLabel", 9)
	get_window().min_size = Vector2i(960, 540)
	reset_camp(0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		var fullscreen := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fullscreen else DisplayServer.WINDOW_MODE_FULLSCREEN)
		get_viewport().set_input_as_handled()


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
