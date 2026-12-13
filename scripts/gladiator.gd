class_name Gladiator
extends Resource

## A single recruit or camp member. Appearance keys are region-locked IDs
## resolved through data/regions.gd.

const ROLES := ["Iron Wall", "Reaper", "Viper", "Harrier"]
const STAT_KEYS := ["str", "agi", "vit", "skl", "mor"]

@export var id: String = ""
@export var name: String = ""
@export var first_name: String = ""
@export var last_name: String = ""
@export var region: String = ""
@export var age: int = 0
@export var personal_info: Dictionary = {}
@export var appearance: Dictionary = {}
@export var role: String = "Viper"
@export var stats: Dictionary = {}
@export var traits: Array[String] = []
@export var scars: Array[String] = []
@export var history: Array[String] = []
@export var exp: int = 0
@export var upgrade_points: int = 0
@export var fatigue: int = 0
@export var injuries: Array[String] = []
@export var injury_days: int = 0
@export var alive: bool = true
@export var fights: int = 0
@export var wins: int = 0
@export var losses: int = 0
@export var kills: int = 0

var full_name: String:
	get:
		var combined := "%s %s" % [first_name, last_name]
		return combined.strip_edges()


func apply_full_name(given_name: String, family_name: String) -> void:
	first_name = given_name
	last_name = family_name
	name = full_name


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


func gain_exp(amount: int) -> int:
	if amount <= 0:
		return 0
	exp += amount
	var points_gained := 0
	while exp >= 100:
		exp -= 100
		upgrade_points += 1
		points_gained += 1
	if points_gained > 0:
		add_history("Earned %d upgrade point(s)." % points_gained)
	return points_gained


func personal_line() -> String:
	var origin := str(personal_info.get("origin", "Unknown origin"))
	var background := str(personal_info.get("background", "Unknown past"))
	return "%s, age %d — %s. Formerly %s." % [origin, age, str(personal_info.get("temperament", "Steady")), background.to_lower()]


func region_perk_text() -> String:
	if region == "rome":
		return "DISCIPLINED FORMATION — Rome: +5% hit and -5% incoming damage while at least 2 Romans stand. Training injury risk -30%."
	return ""
