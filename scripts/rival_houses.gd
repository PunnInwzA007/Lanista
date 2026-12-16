class_name LanistaHouses
extends RefCounted

## Campaigns own a copy of the fixed house records. Bout and market fighters
## are separate Resources, so simulation and transfers cannot edit the baseline.

const InitialDatabase := preload("res://data/initial_database.gd")
const RegionsData := preload("res://data/regions.gd")
const STARTER_COUNT := 4
const HOUSE_FIELDS := ["id", "name", "home", "color", "motto", "region", "identity", "tendencies"]
const FIGHTER_FIELDS := ["id", "first_name", "last_name", "region", "role", "tactical_role"]
static var _baseline := _load_baseline()
static var HOUSES: Array:
	get:
		return new_campaign_houses()


static func is_available() -> bool:
	return not _baseline.is_empty()


static func new_campaign_houses() -> Array:
	return _baseline.duplicate(true)


static func _load_baseline() -> Array:
	return join_baseline({
		"houses": InitialDatabase.section("houses"),
		"gladiators": InitialDatabase.section("gladiators"),
		"house_rosters": InitialDatabase.section("house_rosters"),
	})


# Project the normalized database into ordered campaign-owned squads.
static func join_baseline(data: Variant) -> Array:
	if not data is Dictionary or not data.get("houses") is Array:
		return []
	if not data.get("gladiators") is Dictionary or not data.get("house_rosters") is Array:
		return []
	var houses: Array = data["houses"].duplicate(true)
	var index := {}
	var reserves := {}
	for house in houses:
		if not _has_text_fields(house, ["id", "region_id"]) or index.has(house["id"]):
			return []
		house["region"] = house["region_id"]
		house.erase("region_id")
		house["roster"] = []
		index[house["id"]] = house["roster"]
		reserves[house["id"]] = []
	var assigned := {}
	for link in data["house_rosters"]:
		if not _has_text_fields(link, ["house_id", "gladiator_id", "status", "tactical_role"]):
			return []
		var house_id: String = link["house_id"]
		var fighter_id: String = link["gladiator_id"]
		var core: Variant = data["gladiators"].get(fighter_id)
		if not index.has(house_id) or assigned.has(fighter_id) or not _has_text_fields(core, ["id", "region_id"]):
			return []
		if core["id"] != fighter_id or not link.has("tactical_slot"):
			return []
		var fighter: Dictionary = core.duplicate(true)
		fighter["region"] = fighter["region_id"]
		fighter.erase("region_id")
		fighter["tactical_role"] = link["tactical_role"]
		match link["status"]:
			"starter":
				if not link["tactical_slot"] is String:
					return []
				fighter["tactical_slot"] = link["tactical_slot"]
				index[house_id].append(fighter)
			"reserve":
				if link["tactical_slot"] != null:
					return []
				fighter["tactical_slot"] = ""
				reserves[house_id].append(fighter)
			_:
				return []
		assigned[fighter_id] = true
	if assigned.size() != data["gladiators"].size():
		return []
	for house_id in index:
		if index[house_id].size() != STARTER_COUNT:
			return []
		index[house_id].append_array(reserves[house_id])
	return houses if valid_houses(houses) else []


static func split_baseline(squads: Array) -> Dictionary:
	var houses: Array = []
	var gladiators := {}
	var links: Array = []
	for squad in squads:
		var house: Dictionary = squad.duplicate()
		var roster: Array = house["roster"]
		house.erase("roster")
		house["region_id"] = house["region"]
		house.erase("region")
		houses.append(house)
		for index in roster.size():
			var core: Dictionary = roster[index].duplicate()
			var starter := index < STARTER_COUNT
			links.append({
				"house_id": house["id"], "gladiator_id": core["id"],
				"status": "starter" if starter else "reserve",
				"tactical_slot": core["tactical_slot"] if starter else null,
				"tactical_role": core["tactical_role"],
			})
			core.erase("tactical_slot")
			core.erase("tactical_role")
			core["region_id"] = core["region"]
			core.erase("region")
			gladiators[core["id"]] = core
	return {"houses": houses, "gladiators": gladiators, "house_rosters": links}


static func valid_houses(houses: Variant) -> bool:
	if not houses is Array or houses.is_empty():
		return false
	var house_ids := {}
	var fighter_ids := {}
	for house in houses:
		if not _has_text_fields(house, HOUSE_FIELDS):
			return false
		var id: String = house["id"]
		if id == "player" or house_ids.has(id) or not RegionsData.REGIONS.has(house["region"]):
			return false
		if not Color.html_is_valid(house["color"]):
			return false
		var strength: Variant = house.get("strength")
		if not (strength is float or strength is int) or not (strength >= 0.5 and strength <= 1.5):
			return false
		var roster: Variant = house.get("roster")
		if not roster is Array or roster.size() < STARTER_COUNT + 1:
			return false
		var starters := {}
		for index in roster.size():
			var row: Variant = roster[index]
			if not _valid_fighter(row, index < STARTER_COUNT) or fighter_ids.has(row["id"]):
				return false
			fighter_ids[row["id"]] = true
			if index < STARTER_COUNT:
				var slot: String = row["tactical_slot"]
				if starters.has(slot):
					return false
				starters[slot] = true
		house_ids[id] = true
	return true


static func _valid_fighter(row: Variant, starter: bool) -> bool:
	if not _has_text_fields(row, FIGHTER_FIELDS):
		return false
	if not row["id"].begins_with("rival_") or not RegionsData.REGIONS.has(row["region"]):
		return false
	if row["role"] not in Gladiator.ROLES or not row.get("tactical_slot") is String:
		return false
	if not TacticalRoles.is_valid_role(row["tactical_role"]):
		return false
	if starter and (row["tactical_slot"] not in TacticalRoles.SLOTS or
			row["tactical_role"] not in TacticalRoles.roles_for_row(TacticalRoles.slot_row(row["tactical_slot"]))):
		return false
	if not InitialDatabase.integer_in_range(row.get("age"), 16, 80) or not InitialDatabase.strings(row.get("traits")):
		return false
	var stats: Variant = row.get("stats")
	var affinity: Variant = row.get("role_affinity")
	var appearance: Variant = row.get("appearance")
	if not stats is Dictionary or not affinity is Dictionary or not appearance is Dictionary:
		return false
	for stat in Gladiator.STAT_KEYS:
		if not InitialDatabase.integer_in_range(stats.get(stat), 5, 100):
			return false
	for role in TacticalRoles.ROLES:
		if not InitialDatabase.integer_in_range(affinity.get(role), 1, 5):
			return false
	for category in RegionsData.APPEARANCE:
		if not appearance.get(category) is String or RegionsData.appearance_entry(category, appearance[category]).is_empty():
			return false
	return true


static func _has_text_fields(row: Variant, keys: Array) -> bool:
	if not row is Dictionary:
		return false
	for key in keys:
		if not row.get(key) is String or row[key].is_empty():
			return false
	return true


static func get_house(house_id: String, houses: Variant = null) -> Dictionary:
	for house in _baseline if houses == null else houses:
		if house["id"] == house_id:
			return house.duplicate(true) if houses == null else house
	return {}


static func get_house_by_index(index: int, houses: Variant = null) -> Dictionary:
	var candidates: Array = _baseline if houses == null else houses
	if candidates.is_empty():
		return {}
	var house: Dictionary = candidates[posmod(index, candidates.size())]
	return house.duplicate(true) if houses == null else house


static func house_color(house_id: String) -> Color:
	return Color(get_house(house_id).get("color", "#d3b16b"))


static func make_fighter(row: Dictionary, instance_id: String) -> Gladiator:
	var fighter := Gladiator.new()
	fighter.id = instance_id
	fighter.apply_full_name(row["first_name"], row["last_name"])
	fighter.age = int(row["age"])
	fighter.region = row["region"]
	fighter.role = row["role"]
	fighter.tactical_role = row["tactical_role"]
	fighter.tactical_slot = row["tactical_slot"]
	fighter.traits.assign(row["traits"])
	fighter.appearance = row["appearance"].duplicate()
	for stat in Gladiator.STAT_KEYS:
		fighter.stats[stat] = int(row["stats"][stat])
	for role in TacticalRoles.ROLES:
		fighter.role_affinity[role] = int(row["role_affinity"][role])
	return fighter
