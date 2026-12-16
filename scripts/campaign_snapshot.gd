extends RefCounted
## Explicit v1 JSON representation of a Lanista 0.2.x campaign.

const Camp := preload("res://scripts/camp_manager.gd")
const Regions := preload("res://data/regions.gd")
const CAMPAIGN_FIELDS := {
	"gold": 0, "reputation": 0, "day": 0, "house_name": "",
	"starting_budget_id": "", "starting_tier": "", "scout_level": 0,
	"championships": 0, "tactical_posture": "", "lineup": [""],
	"tactical_grid": {"*": ""}, "report_expiry": {"*": 0},
	"relationships": {"*": {"ally": "", "rival": ""}},
	"memorial": [{"name": "", "role": "", "region": "", "wins": 0, "kills": 0, "day": 0, "cause": ""}],
	"match_history": [{"day": 0, "enemy": "", "won": false, "intensity": 0, "deaths": [""], "purse": 0}],
	"log_entries": [""],
	"circuit": {"wins": 0, "losses": 0, "points": 0},
	"house_records": {"*": {"wins": 0, "losses": 0, "points": 0, "played": 0, "rivalry": 0}},
	"facilities": {"training_yard": 0, "infirmary": 0, "scout_hall": 0, "market": 0},
	"transfer_listings": {"*": {"price": 0, "day": 0, "market_value": 0}},
	"transfer_offers": [{"id": "", "fighter_id": "", "fighter_name": "", "price": 0,
		"house_id": "", "house_name": "", "day": 0}],
	"_market_serial": 0, "_offer_serial": 0, "_enemy_serial": 0,
	"_calendar_serial": 0, "_next_calendar_day": 0, "_calendar_gap_index": 0,
}
const DEBRIEF := {
	"outcome": "", "arena": "", "circuit_rank": 0, "circuit_points": 0,
	"injuries": [""], "rival_fallen": [""], "rival_recruits": [""],
	"moments": [{"round": 0, "text": ""}],
}
const FIGHTER_FIELDS := {
	"id": "", "name": "", "first_name": "", "last_name": "", "region": "", "age": 0,
	"personal_info": {"*": ""}, "appearance": {"*": ""}, "role": "",
	"tactical_role": "", "tactical_slot": "", "role_affinity": {"*": 0},
	"stats": {"str": 0, "agi": 0, "vit": 0, "skl": 0, "mor": 0},
	"traits": [""], "scars": [""], "history": [""], "exp": 0, "upgrade_points": 0,
	"fatigue": 0, "injuries": [""], "injury_days": 0, "alive": false,
	"fights": 0, "wins": 0, "losses": 0, "kills": 0,
}
const SUMMARY := {
	"won": false, "enemy_name": "", "intensity": 0, "rounds": 0, "outcome": "",
	"dead": [""], "exp_gains": [""], "injuries": [""], "house_id": "", "house_name": "",
	"arena_name": "", "arena_description": "", "purse": 0, "champion": false, "message": "",
	"circuit_record": "", "circuit_points": 0, "circuit_rank": 0,
}
const SUMMARY_OPTIONAL := {"grudge_bonus": 0, "downtime_event": ""}
const ARENA := {"id": "", "name": "", "description": "", "hit": 0.0, "damage": 0.0,
	"crit": 0.0, "guard": 0.0, "intensity": 0.0}
const EVENT := {"id": "", "day": 0, "tier_index": 0, "tier_name": "", "entry": 0,
	"purse": 0, "house_id": "", "house_name": "", "house_color": "",
	"opponent_name": "", "arena": ARENA, "status": ""}
const BRACKET := {"tier_index": 0, "tier_name": "", "round": 0, "rounds": 0, "entry_paid": 0}
const BOUT := {"tier_index": 0, "tier_name": "", "round": 0, "rounds": 0, "purse": 0,
	"enemy_name": "", "house_id": "", "house_name": "", "house_color": "", "arena": ARENA,
	"player": [""], "enemy": [FIGHTER_FIELDS]}
const RIVAL_DEATH := {"id": "", "house_id": "", "name": "", "day": 0, "cause": ""}
const MARKET := {"price": 0, "house_id": "", "house_name": "", "house_color": "",
	"gladiator": FIGHTER_FIELDS}


static func encode(camp: Camp) -> Dictionary:
	var data := _capture(camp, CAMPAIGN_FIELDS)
	data["last_match_summary"] = camp.last_match_summary
	data["calendar"] = camp.calendar
	data["rival_transfer_links"] = true
	data["rival_fallen"] = camp.rival_fallen
	data["rival_baseline"] = Camp.HousesData.split_baseline(camp.rival_houses)
	data["tournament"] = camp.tournament
	data["rng_state"] = str(camp._rng.state)
	data["scout"] = {
		"region": camp.scout.selected_region,
		"next_id": camp.scout._next_id,
		"rng_state": str(camp.scout._rng.state),
		"roster": _encode_fighters(camp.scout.roster),
		"recruits": _encode_fighters(camp.scout.recruits),
	}
	data["transfer_market"] = []
	for item in camp.transfer_market:
		var row := item.duplicate()
		row["gladiator"] = _capture(item["gladiator"], FIGHTER_FIELDS)
		data["transfer_market"].append(row)
	var bout := camp.pending_match.duplicate()
	if not bout.is_empty():
		var player_ids: Array[String] = []
		for fighter in camp.lineup_gladiators():
			player_ids.append(fighter.id)
		bout["player"] = player_ids
		bout["enemy"] = _encode_fighters(bout["enemy"])
	data["pending_match"] = bout
	return data


static func decode(data: Variant) -> Camp:
	if not _matches(data, CAMPAIGN_FIELDS):
		return null
	var scout_data: Variant = data.get("scout")
	if not _matches(scout_data, {"region": "", "next_id": 0, "rng_state": "",
			"roster": [FIGHTER_FIELDS], "recruits": [FIGHTER_FIELDS]}):
		return null
	if not _valid_rng(data.get("rng_state")) or not _valid_rng(scout_data["rng_state"]):
		return null
	if not _matches(data.get("calendar"), [EVENT]) or not _matches(data.get("transfer_market"), [MARKET]):
		return null
	var bracket: Variant = data.get("tournament")
	var bout: Variant = data.get("pending_match")
	if not _valid_schedule(data, bracket, bout):
		return null
	if not Camp.BUDGET_PRESETS.has(data["starting_budget_id"]) or not Camp.TIER_PRESETS.has(data["starting_tier"]):
		return null
	if not Camp.TacticsData.is_valid(data["tactical_posture"]) or not Regions.REGIONS.has(scout_data["region"]):
		return null
	if data["day"] < 1 or data["day"] > 1000000 or data["scout_level"] > 5:
		return null
	for level in data["facilities"].values():
		if level > Camp.FacilitiesData.max_level():
			return null
	for field in ["_market_serial", "_offer_serial", "_enemy_serial", "_calendar_serial"]:
		if data[field] < 1:
			return null
	var summary: Variant = data.get("last_match_summary")
	if not summary is Dictionary:
		return null
	if not summary.is_empty():
		if not _matches(summary, SUMMARY):
			return null
		for field in SUMMARY_OPTIONAL:
			if summary.has(field) and not _matches(summary[field], SUMMARY_OPTIONAL[field]):
				return null
		summary = _convert(summary, SUMMARY)
		summary = _convert(summary, SUMMARY_OPTIONAL)
	var camp := Camp.new(1)
	# Existing v1 saves predate the baseline database. Keep their campaign
	# progress and load the installed baseline for future rival bouts.
	if data.has("rival_baseline"):
		camp.rival_houses = Camp.HousesData.join_baseline(data["rival_baseline"])
	elif data.has("rival_houses"):
		if not Camp.HousesData.valid_houses(data["rival_houses"]):
			return null
		camp.rival_houses = data["rival_houses"].duplicate(true)
	if camp.rival_houses.is_empty():
		return null
	var rival_fallen: Variant = data.get("rival_fallen", [])
	if not _matches(rival_fallen, [RIVAL_DEATH]):
		return null
	camp.rival_fallen.assign(_convert(rival_fallen, [RIVAL_DEATH]))
	_restore(camp, data, CAMPAIGN_FIELDS)
	var debrief_ids := {}
	for row in camp.match_history:
		if not row.has("debrief"):
			continue
		var bout_id: Variant = row.get("bout_id")
		if not bout_id is String or bout_id.is_empty() or debrief_ids.has(bout_id):
			return null
		if not _matches(row["debrief"], DEBRIEF) or row["debrief"]["moments"].size() > 3:
			return null
		debrief_ids[bout_id] = true
		row["debrief"] = _convert(row["debrief"], DEBRIEF)
	camp.calendar.assign(_convert(data["calendar"], [EVENT]))
	camp.tournament = _convert(bracket, BRACKET)
	camp.last_match_summary = summary
	camp._rng.state = int(data["rng_state"])
	camp.scout.selected_region = scout_data["region"]
	camp.scout._next_id = int(scout_data["next_id"])
	camp.scout._rng.state = int(scout_data["rng_state"])
	var fighter_ids := {}
	if not _restore_fighters(camp.scout.roster, scout_data["roster"], fighter_ids):
		return null
	if not _restore_fighters(camp.scout.recruits, scout_data["recruits"], fighter_ids):
		return null
	if not _valid_lineup(camp) or camp.scout._next_id < 1:
		return null
	for row in data["transfer_market"]:
		if not Color.html_is_valid(row["house_color"]):
			return null
		var market_fighters: Array[Gladiator] = []
		if not _restore_fighters(market_fighters, [row["gladiator"]], fighter_ids):
			return null
		var item: Dictionary = _convert(row, MARKET)
		if row.has("reserve_id") and not row["reserve_id"] is String:
			return null
		var market_fighter := market_fighters[0]
		var reserve_id: String = row.get("reserve_id", _legacy_reserve_id(camp, market_fighter, row["house_id"]))
		if not reserve_id.is_empty() and camp.rival_reserve_index(row["house_id"], reserve_id) < 0:
			return null
		item["reserve_id"] = reserve_id
		item["gladiator"] = market_fighters[0]
		camp.transfer_market.append(item)
	if not data.get("rival_transfer_links", false):
		_reconcile_legacy_purchases(camp)
	for id in fighter_ids:
		if not _serial_follows(id, "g", camp.scout._next_id) or not _serial_follows(id, "tm", camp._market_serial):
			return null
	if not bout.is_empty():
		var players: Array[Gladiator] = []
		for id in bout["player"]:
			var fighter: Gladiator = camp.find_gladiator(id)
			if fighter == null or players.has(fighter):
				return null
			players.append(fighter)
		var enemies: Array[Gladiator] = []
		if not _restore_fighters(enemies, bout["enemy"], fighter_ids):
			return null
		camp.pending_match = _convert(bout, BOUT)
		# The previous save format already persisted the next enemy-card serial.
		camp.pending_match["bout_id"] = bout.get("bout_id", "bout_%d" % (camp._enemy_serial - 1))
		camp.pending_match["player"] = players
		camp.pending_match["enemy"] = enemies
	return camp


# The first four market IDs were the only baseline reserve listings in old saves.
static func _legacy_reserve_id(camp: Camp, fighter: Gladiator, house_id: String) -> String:
	var house := camp.get_rival_house(house_id)
	var position := camp.rival_houses.find(house)
	if position < 0 or position >= 4 or fighter.id != "tm%03d" % (position + 1):
		return ""
	var roster: Array = house["roster"]
	for index in range(Camp.HousesData.STARTER_COUNT, roster.size()):
		var row: Dictionary = roster[index]
		if fighter.first_name == row["first_name"] and fighter.last_name == row["last_name"] and fighter.region == row["region"]:
			return row["id"]
	return ""


static func _reconcile_legacy_purchases(camp: Camp) -> void:
	for index in mini(4, camp.rival_houses.size()):
		var fighter: Gladiator = camp.find_gladiator("tm%03d" % (index + 1))
		var house: Dictionary = camp.rival_houses[index]
		if fighter == null or not fighter.history.has("Signed from %s." % house["name"]):
			continue
		var reserve_id := _legacy_reserve_id(camp, fighter, house["id"])
		var reserve_index := camp.rival_reserve_index(house["id"], reserve_id)
		if reserve_index >= 0:
			house["roster"].remove_at(reserve_index)


static func _valid_schedule(data: Dictionary, bracket: Variant, bout: Variant) -> bool:
	if not bracket is Dictionary or not bout is Dictionary:
		return false
	if not bracket.is_empty():
		if not _matches(bracket, BRACKET) or bracket["tier_index"] >= Camp.TOURNAMENTS.size():
			return false
		if bracket["rounds"] != Camp.CHAMPION_ROUNDS or bracket["round"] < 1 or bracket["round"] > bracket["rounds"]:
			return false
		if bracket.has("event_id") and not bracket["event_id"] is String:
			return false
	if not bout.is_empty():
		if bracket.is_empty() or not _matches(bout, BOUT):
			return false
		if data["_enemy_serial"] < 2 or (bout.has("bout_id") and bout["bout_id"] != "bout_%d" % (int(data["_enemy_serial"]) - 1)):
			return false
		if bout["tier_index"] != bracket["tier_index"] or bout["round"] != bracket["round"] or bout["rounds"] != bracket["rounds"]:
			return false
		if bout["player"].size() > 4 or bout["enemy"].size() != 4 or not _valid_arena_card(bout):
			return false
	if data["_next_calendar_day"] < data["day"] or data["_next_calendar_day"] > data["day"] + Camp.CALENDAR_LOOKAHEAD + 7:
		return false
	var event_ids := {}
	for row in data["calendar"]:
		if row["tier_index"] >= Camp.TOURNAMENTS.size() or event_ids.has(row["id"]) or not _valid_arena_card(row):
			return false
		if not _serial_follows(row["id"], "evt_", data["_calendar_serial"]):
			return false
		event_ids[row["id"]] = true
	if bracket.has("event_id") and not event_ids.has(bracket["event_id"]):
		return false
	for row in data["transfer_offers"]:
		if not _serial_follows(row["id"], "offer_", data["_offer_serial"]):
			return false
	return true


static func _valid_arena_card(card: Dictionary) -> bool:
	if not Color.html_is_valid(card["house_color"]):
		return false
	var arena: Dictionary = card["arena"]
	var catalog_entry := Camp.ArenaData.get_condition(arena["id"])
	if catalog_entry["id"] != arena["id"]:
		return false
	for modifier in ["hit", "damage", "crit", "guard", "intensity"]:
		if not is_equal_approx(arena[modifier], catalog_entry[modifier]):
			return false
	return true


static func _valid_lineup(camp: Camp) -> bool:
	if camp.lineup.size() > 4 or camp.tactical_grid.size() != camp.lineup.size():
		return false
	var assigned := {}
	for slot in camp.tactical_grid:
		var id: String = camp.tactical_grid[slot]
		var fighter: Gladiator = camp.find_gladiator(id)
		if slot not in TacticalRoles.SLOTS or id not in camp.lineup or assigned.has(id) or fighter == null:
			return false
		if slot != fighter.tactical_slot or fighter.tactical_role not in TacticalRoles.roles_for_row(TacticalRoles.slot_row(slot)):
			return false
		assigned[id] = true
	for id in camp.lineup:
		if not assigned.has(id):
			return false
	return true


static func _capture(source: Object, fields: Dictionary) -> Dictionary:
	var data := {}
	for field in fields:
		data[field] = source.get(field)
	return data


static func _restore(target: Object, data: Dictionary, fields: Dictionary) -> void:
	for field in fields:
		var value: Variant = _convert(data[field], fields[field])
		if value is Array:
			# assign() converts the JSON array into the destination's typed array.
			var destination: Array = target.get(field)
			destination.assign(value)
		else:
			target.set(field, value)


static func _convert(value: Variant, template: Variant) -> Variant:
	match typeof(template):
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			return float(value)
		TYPE_ARRAY:
			var items: Array = []
			for item in value:
				items.append(_convert(item, template[0]))
			return items
		TYPE_DICTIONARY:
			var fields: Dictionary = value.duplicate()
			for key in value:
				if template.has("*"):
					fields[key] = _convert(value[key], template["*"])
				elif template.has(key):
					fields[key] = _convert(value[key], template[key])
			return fields
	return value


static func _encode_fighters(fighters: Array) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for fighter in fighters:
		rows.append(_capture(fighter, FIGHTER_FIELDS))
	return rows


static func _restore_fighters(target: Array[Gladiator], rows: Array, ids: Dictionary) -> bool:
	for row in rows:
		var id: String = row["id"]
		if id.is_empty() or ids.has(id) or not Regions.REGIONS.has(row["region"]) or row["role"] not in Gladiator.ROLES:
			return false
		if not row["alive"] or row["fatigue"] > 100 or row["exp"] >= 100:
			return false
		if not row["tactical_slot"].is_empty() and row["tactical_slot"] not in TacticalRoles.SLOTS:
			return false
		if not row["tactical_role"].is_empty() and not TacticalRoles.is_valid_role(row["tactical_role"]):
			return false
		for score in row["role_affinity"].values():
			if score < 1 or score > 5:
				return false
		for stat in row["stats"].values():
			if stat > 100:
				return false
		var fighter := Gladiator.new()
		_restore(fighter, row, FIGHTER_FIELDS)
		target.append(fighter)
		ids[id] = true
	return true


static func _serial_follows(id: String, prefix: String, next: int) -> bool:
	var suffix := id.trim_prefix(prefix)
	return suffix == id or (suffix.is_valid_int() and int(suffix) > 0 and int(suffix) < next)


static func _valid_rng(value: Variant) -> bool:
	return value is String and value.is_valid_int() and str(int(value)) == value


# The templates describe JSON types and required keys. A wildcard describes a
# dynamic dictionary, while an empty template accepts a plain JSON dictionary.
static func _matches(value: Variant, template: Variant) -> bool:
	match typeof(template):
		TYPE_INT:
			return (value is float or value is int) and value >= 0 and value <= 2147483647 and value == floor(value)
		TYPE_FLOAT:
			return (value is float or value is int) and is_finite(value)
		TYPE_ARRAY:
			if not value is Array:
				return false
			for item in value:
				if not _matches(item, template[0]):
					return false
			return true
		TYPE_DICTIONARY:
			if not value is Dictionary:
				return false
			if template.has("*"):
				for item in value.values():
					if not _matches(item, template["*"]):
						return false
			else:
				for field in template:
					if not value.has(field) or not _matches(value[field], template[field]):
						return false
			return true
	return typeof(value) == typeof(template)
