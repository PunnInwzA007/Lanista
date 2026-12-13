class_name Gladiator
extends Resource

## A single recruit or camp member. Appearance keys are region-locked IDs
## resolved through data/regions.gd.

const ROLES := ["Iron Wall", "Reaper", "Viper", "Harrier"]
const STAT_KEYS := ["str", "agi", "vit", "skl", "mor"]

@export var id: String = ""
@export var name: String = ""
@export var region: String = ""
@export var appearance: Dictionary = {}
@export var role: String = "Viper"
@export var stats: Dictionary = {}
@export var traits: Array[String] = []
@export var scars: Array[String] = []
@export var history: Array[String] = []
@export var fatigue: int = 0
@export var injuries: Array[String] = []
@export var injury_days: int = 0
@export var alive: bool = true
@export var fights: int = 0
@export var wins: int = 0
@export var losses: int = 0
@export var kills: int = 0


func is_available() -> bool:
	return alive and injury_days <= 0 and fatigue < 90


func add_injury(injury: String, recovery_days: int) -> void:
	if injury.is_empty():
		return
	if not injuries.has(injury):
		injuries.append(injury)
	injury_days = maxi(injury_days, recovery_days)
	add_history("Suffered %s." % injury.to_lower())

func add_history(entry: String) -> void:
	if entry.is_empty():
		return
	history.append(entry)


func get_stat(stat_id: String) -> int:
	return int(stats.get(stat_id, 0))


func stat_total() -> int:
	var total := 0
	for stat_id in STAT_KEYS:
		total += get_stat(stat_id)
	return total


func has_trait(trait_name: String) -> bool:
	return traits.has(trait_name)
