extends Node

## Autoload bridge that keeps one camp alive across camp, scout, and match scenes.

const CampManagerScript := preload("res://scripts/camp_manager.gd")

var camp


func _ready() -> void:
	reset_camp(0)


func reset_camp(seed_value: int = 0) -> void:
	camp = CampManagerScript.new(seed_value)
	camp.seed_founding_roster()
