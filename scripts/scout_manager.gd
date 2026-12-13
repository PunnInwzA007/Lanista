class_name ScoutManager
extends RefCounted

## Builds region-locked recruit pools and tracks the player's camp roster.

signal recruits_changed
signal roster_changed

const RegionsData := preload("res://data/regions.gd")
const GladiatorScript := preload("res://scripts/gladiator.gd")

const DEFAULT_RECRUIT_COUNT := 3
const NEUTRAL_TRAITS := [
	"Quick Learner", "Cool-Headed", "Restless", "Methodical", "Lucky",
	"Grim", "Opportunist", "Iron Jaw", "Light-Footed", "Showman",
]
const SCAR_POOL := [
	"Split brow", "Knuckle scars", "Old shoulder wound", "Notched ear",
	"Hamstring scar",
]
const ROLE_MODIFIERS := {
	"Iron Wall": {"str": 4, "agi": -5, "vit": 11, "skl": 2, "mor": 3},
	"Reaper": {"str": 11, "agi": 2, "vit": 1, "skl": 4, "mor": -3},
	"Viper": {"str": -3, "agi": 11, "vit": -4, "skl": 8, "mor": 1},
	"Harrier": {"str": 1, "agi": 8, "vit": 1, "skl": 3, "mor": 6},
}

var recruits: Array[Gladiator] = []
var roster: Array[Gladiator] = []
var selected_region: String = "rome"

var _rng := RandomNumberGenerator.new()
var _next_id: int = 1


func _init(seed_value: int = 0) -> void:
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value


func select_region(region_id: String) -> bool:
	if not RegionsData.REGIONS.has(region_id):
		return false
	selected_region = region_id
	clear_recruits()
	return true


func scout(count: int = DEFAULT_RECRUIT_COUNT) -> Array[Gladiator]:
	var data := RegionsData.get_region(selected_region)
	if data.is_empty():
		return recruits

	recruits.clear()
	count = clampi(count, 1, 6)
	var names: Array = data.get("name_pool", []).duplicate()
	_shuffle(names)

	for _index in count:
		var gladiator := GladiatorScript.new()
		gladiator.id = _make_id()
		var given_name := str(names.pop_back()) if not names.is_empty() else "Recruit"
		var surnames: Array = RegionsData.get_surnames(selected_region)
		var family_name := _pick(surnames) if not surnames.is_empty() else "Unnamed"
		gladiator.apply_full_name(given_name, family_name)
		gladiator.region = selected_region
		var personal: Dictionary = RegionsData.get_personal(selected_region)
		var ages: Array = personal.get("ages", [18, 34])
		gladiator.age = _rng.randi_range(int(ages[0]), int(ages[1]))
		gladiator.personal_info = {
			"origin": _pick(personal.get("origins", [])),
			"background": _pick(personal.get("backgrounds", [])),
			"temperament": _pick(personal.get("temperaments", [])),
			"quirk": _pick(personal.get("quirks", [])),
			"note": _pick(personal.get("notes", [])),
		}
		gladiator.appearance = {
			"skin": _pick(data.get("skin", [])),
			"hair_color": _pick(data.get("hair_color", [])),
			"hair_style": _pick(data.get("hair_style", [])),
		}
		gladiator.role = _pick_role(data.get("favored_roles", []))
		gladiator.stats = _roll_stats(gladiator.role)
		gladiator.traits = _roll_traits(data.get("favored_traits", []))
		gladiator.scars = _roll_scars()
		gladiator.add_history("Scouted from %s." % str(data.get("name", selected_region)))
		recruits.append(gladiator)

	recruits_changed.emit()
	return recruits.duplicate()


func recruit(gladiator: Gladiator) -> bool:
	if gladiator == null or not recruits.has(gladiator) or roster.has(gladiator):
		return false
	recruits.erase(gladiator)
	roster.append(gladiator)
	gladiator.add_history("Recruited into the camp.")
	recruits_changed.emit()
	roster_changed.emit()
	return true


func clear_recruits() -> void:
	recruits.clear()
	recruits_changed.emit()


func roster_size() -> int:
	return roster.size()


func discard_recruit(gladiator: Gladiator) -> bool:
	if gladiator == null or not recruits.has(gladiator):
		return false
	recruits.erase(gladiator)
	recruits_changed.emit()
	return true


func dismiss_gladiator(gladiator: Gladiator) -> bool:
	if gladiator == null or not roster.has(gladiator):
		return false
	roster.erase(gladiator)
	roster_changed.emit()
	return true


func _make_id() -> String:
	var new_id := "g%03d" % _next_id
	_next_id += 1
	return new_id


func _pick(values: Array) -> String:
	if values.is_empty():
		return ""
	return str(values[_rng.randi_range(0, values.size() - 1)])


func _pick_role(favored_roles: Array) -> String:
	if not favored_roles.is_empty() and _rng.randf() < 0.7:
		return str(_pick(favored_roles))
	return str(GladiatorScript.ROLES[_rng.randi_range(0, GladiatorScript.ROLES.size() - 1)])


func _roll_stats(role: String) -> Dictionary:
	var modifiers: Dictionary = ROLE_MODIFIERS.get(role, {})
	var result := {}
	for stat_id in GladiatorScript.STAT_KEYS:
		var base := _rng.randi_range(38, 62)
		result[stat_id] = clampi(base + int(modifiers.get(stat_id, 0)), 20, 92)
	return result


func _roll_traits(favored_traits: Array) -> Array[String]:
	var chosen: Array[String] = []
	if not favored_traits.is_empty():
		chosen.append(str(_pick(favored_traits)))

	var target := 2 if _rng.randf() < 0.55 else 3
	var weighted: Array = []
	for trait_name in favored_traits:
		weighted.append(str(trait_name))
		weighted.append(str(trait_name))
	for trait_name in NEUTRAL_TRAITS:
		weighted.append(str(trait_name))
	_shuffle(weighted)

	while chosen.size() < target and not weighted.is_empty():
		var candidate := str(weighted.pop_back())
		if not chosen.has(candidate):
			chosen.append(candidate)
	return chosen


func _roll_scars() -> Array[String]:
	var result: Array[String] = []
	if _rng.randf() < 0.3:
		result.append(str(_pick(SCAR_POOL)))
	if _rng.randf() < 0.08:
		var second := str(_pick(SCAR_POOL))
		if not result.has(second):
			result.append(second)
	return result


func _shuffle(values: Array) -> void:
	for index in range(values.size() - 1, 0, -1):
		var swap_index := _rng.randi_range(0, index)
		var held = values[index]
		values[index] = values[swap_index]
		values[swap_index] = held
