class_name CampManager
extends RefCounted

## Persistent Phase 2 camp state: economy, progression, scouting contracts,
## relationships, memorial, and tournament brackets.

signal state_changed
signal log_added(text: String)

const ScoutManagerScript := preload("res://scripts/scout_manager.gd")
const GladiatorScript := preload("res://scripts/gladiator.gd")
const RegionsData := preload("res://data/regions.gd")
const HousesData := preload("res://scripts/rival_houses.gd")
const ArenaData := preload("res://scripts/arena_conditions.gd")
const FacilitiesData := preload("res://scripts/facilities.gd")
const TacticalData := preload("res://scripts/tactical_roles.gd")
const TacticsData := preload("res://scripts/tactics.gd")

const STARTING_GOLD := 500
const STARTING_REPUTATION := 2
const BUDGET_PRESETS := {
	"scavenger": {"name": "Scavenger", "gold": 250, "blurb": "A lean purse and hungry fighters."},
	"standard": {"name": "Standard", "gold": 500, "blurb": "Enough coin to train, sign, and recover."},
	"patron": {"name": "Patron-Backed", "gold": 900, "blurb": "A wealthy patron opens the ludus doors."},
}
const TIER_PRESETS := {
	"rookies": {
		"name": "Rookies",
		"stat_bonus": 0,
		"age_bonus": 0,
		"blurb": "Untested fighters with room to grow.",
	},
	"seasoned": {
		"name": "Seasoned",
		"stat_bonus": 9,
		"age_bonus": 2,
		"blurb": "Proven hands who know the sand.",
	},
	"veterans": {
		"name": "Veterans",
		"stat_bonus": 18,
		"age_bonus": 4,
		"blurb": "Hardened arena survivors with high stars.",
	},
}
const SCOUT_UPGRADE_COSTS := {1: 80, 2: 150, 3: 280, 4: 450, 5: 700}
const SCOUT_BATCH_RANGE := {0: [0, 0], 1: [2, 3], 2: [3, 4], 3: [4, 5], 4: [5, 6], 5: [6, 7]}
const SCOUT_STAR_CAPS := {0: 2.5, 1: 2.5, 2: 3.0, 3: 3.5, 4: 4.5, 5: 5.0}
const SCOUT_RUN_COSTS := {0: 0, 1: 20, 2: 35, 3: 50, 4: 65, 5: 80}
const TRAIN_COST := 25
const REST_COST := 10
const REPORT_DAYS := 3
const CHAMPION_ROUNDS := 3
const CALENDAR_LOOKAHEAD := 45
const CALENDAR_GAPS := [5, 7, 4, 6, 5, 4, 7]
const CALENDAR_YEAR := 2026
const CALENDAR_START_MONTH := 12
const CALENDAR_START_DAY := 1
const MONTH_NAMES := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
const MONTH_ABBR := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
const CALENDAR_TIER_PATTERN := [0, 1, 0, 2, 1, 0, 2]
const MINOR_INJURIES := ["Deep cut", "Bruised ribs", "Sprained wrist", "Black eye"]
const MODERATE_INJURIES := ["Cracked ribs", "Torn shoulder", "Bad knee", "Damaged hand"]
const SEVERE_INJURIES := ["Concussion", "Shattered elbow", "Broken leg", "Torn tendon"]
const TRAINING_STATS := ["str", "agi", "vit", "skl", "mor"]
const TOURNAMENTS := [
	{
		"id": "bronze",
		"name": "Bronze Pit",
		"entry": 0,
		"purse": 160,
		"rep": 1,
		"min_rep": 0,
		"strength": 0.9,
		"blurb": "A muddy proving ground for new ludus blood.",
	},
	{
		"id": "marble",
		"name": "Marble League",
		"entry": 120,
		"purse": 400,
		"rep": 3,
		"min_rep": 3,
		"strength": 1.0,
		"blurb": "Polished arenas, sharper blades, richer patrons.",
	},
	{
		"id": "imperial",
		"name": "Imperial Games",
		"entry": 350,
		"purse": 950,
		"rep": 7,
		"min_rep": 8,
		"strength": 1.12,
		"blurb": "The Emperor's gaze. Only the strongest ludus survive.",
	},
]

var scout
const BoutDebrief := preload("res://scripts/bout_debrief.gd")

var rival_fallen: Array[Dictionary] = []
var rival_houses: Array = HousesData.new_campaign_houses()
var gold: int = STARTING_GOLD
var reputation: int = STARTING_REPUTATION
var day: int = 1
var lineup: Array[String] = []
var tactical_grid: Dictionary = {}
var tactical_posture: String = "balanced"
var report_expiry: Dictionary = {}
var relationships: Dictionary = {}
var memorial: Array[Dictionary] = []
var match_history: Array[Dictionary] = []
var log_entries: Array[String] = []
var tournament: Dictionary = {}
var pending_match: Dictionary = {}
var _launched_bout_id := ""
var _settling_bout := false
var calendar: Array[Dictionary] = []
var house_name: String = "Ludus Lanista"
var starting_budget_id: String = "standard"
var starting_tier: String = "rookies"
var scout_level: int = 0
var transfer_market: Array[Dictionary] = []
var transfer_listings: Dictionary = {}
var transfer_offers: Array[Dictionary] = []
var _market_serial: int = 1
var _offer_serial: int = 1
var championships: int = 0
var last_match_summary: Dictionary = {}
var circuit: Dictionary = {"wins": 0, "losses": 0, "points": 0}
var house_records: Dictionary = {}
var facilities: Dictionary = {
	"training_yard": 0,
	"infirmary": 0,
	"scout_hall": 0,
	"market": 0,
}

var _rng := RandomNumberGenerator.new()
var _enemy_serial: int = 1
var _calendar_serial: int = 1
var _next_calendar_day: int = 1
var _calendar_gap_index: int = 0


func _init(seed_value: int = 0) -> void:
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value
	scout = ScoutManagerScript.new(seed_value)
	scout.recruits_changed.connect(_on_scout_changed)
	scout.roster_changed.connect(_on_scout_changed)
	_init_circuit()
	_ensure_calendar()
	_log("The ludus opens its gates. %s begins." % date_label(day))


func _init_circuit() -> void:
	for house in rival_houses:
		house_records[str(house.get("id", ""))] = {
			"wins": 0,
			"losses": 0,
			"points": 0,
			"played": 0,
			"rivalry": 0,
		}


func circuit_record_text() -> String:
	return "%d-%d  /  %d pts" % [int(circuit.get("wins", 0)), int(circuit.get("losses", 0)), int(circuit.get("points", 0))]


func get_rival_house(house_id: String) -> Dictionary:
	return HousesData.get_house(house_id, rival_houses)


func get_circuit_standings() -> Array[Dictionary]:
	var rows: Array[Dictionary] = [{
		"id": "player",
		"name": house_name.to_upper(),
		"played": int(circuit.get("wins", 0)) + int(circuit.get("losses", 0)),
		"wins": int(circuit.get("wins", 0)),
		"losses": int(circuit.get("losses", 0)),
		"points": int(circuit.get("points", 0)),
		"rivalry": 0,
		"is_player": true,
		"color": "#d3b16b",
	}]
	for house in rival_houses:
		var house_id := str(house.get("id", ""))
		var record: Dictionary = house_records.get(house_id, {})
		rows.append({
			"id": house_id,
			"name": str(house.get("name", "")),
			"played": int(record.get("played", 0)),
			"wins": int(record.get("wins", 0)),
			"losses": int(record.get("losses", 0)),
			"points": int(record.get("points", 0)),
			"rivalry": int(record.get("rivalry", 0)),
			"is_player": false,
			"color": str(house.get("color", "#d3b16b")),
		})
	rows.sort_custom(func(a, b):
		if int(a.get("points", 0)) != int(b.get("points", 0)):
			return int(a.get("points", 0)) > int(b.get("points", 0))
		if int(a.get("wins", 0)) != int(b.get("wins", 0)):
			return int(a.get("wins", 0)) > int(b.get("wins", 0))
		return int(a.get("losses", 0)) < int(b.get("losses", 0))
	)
	for index in rows.size():
		rows[index]["rank"] = index + 1
	return rows


func _apply_circuit_result(house_id: String, won: bool) -> void:
	if won:
		circuit["wins"] = int(circuit.get("wins", 0)) + 1
		circuit["points"] = int(circuit.get("points", 0)) + 3
	else:
		circuit["losses"] = int(circuit.get("losses", 0)) + 1
	if not house_records.has(house_id):
		return
	var record: Dictionary = house_records[house_id]
	record["played"] = int(record.get("played", 0)) + 1
	record["rivalry"] = int(record.get("rivalry", 0)) + (1 if won else 2)
	if won:
		record["losses"] = int(record.get("losses", 0)) + 1
	else:
		record["wins"] = int(record.get("wins", 0)) + 1
		record["points"] = int(record.get("points", 0)) + 3
	_simulate_background_circuit(house_id)


func _simulate_background_circuit(exclude_house_id: String) -> void:
	var available: Array = []
	for house in rival_houses:
		var house_id := str(house.get("id", ""))
		if house_id != exclude_house_id:
			available.append(house)
	if available.size() < 2:
		return
	var first: Dictionary = available[_rng.randi_range(0, available.size() - 1)]
	var others: Array = available.filter(func(item): return item != first)
	var second: Dictionary = others[_rng.randi_range(0, others.size() - 1)]
	var first_wins := _rng.randf() < 0.5
	for entry in [[first, first_wins], [second, not first_wins]]:
		var house: Dictionary = entry[0]
		var winner: bool = entry[1]
		var house_id := str(house.get("id", ""))
		if not house_records.has(house_id):
			continue
		var record: Dictionary = house_records[house_id]
		record["played"] = int(record.get("played", 0)) + 1
		if winner:
			record["wins"] = int(record.get("wins", 0)) + 1
			record["points"] = int(record.get("points", 0)) + 3
		else:
			record["losses"] = int(record.get("losses", 0)) + 1


func seed_founding_roster(count: int = 8, tier_id: String = "") -> void:
	if not scout.roster.is_empty():
		return
	var resolved_tier := tier_id if not tier_id.is_empty() else starting_tier
	if not TIER_PRESETS.has(resolved_tier):
		resolved_tier = "rookies"
	starting_tier = resolved_tier
	var tier: Dictionary = TIER_PRESETS[resolved_tier]
	var stat_bonus := int(tier.get("stat_bonus", 0))
	var age_bonus := int(tier.get("age_bonus", 0))
	var regions := ["rome", "britain", "siam", "africa", "germania", "middle_east", "rome", "britain"]
	var roles := ["Iron Wall", "Reaper", "Viper", "Harrier", "Iron Wall", "Reaper", "Viper", "Harrier"]
	count = clampi(count, 4, 8)
	for index in count:
		scout.select_region(str(regions[index % regions.size()]))
		var batch: Array = scout.scout(1)
		if batch.is_empty():
			continue
		var fighter = batch[0]
		fighter.role = str(roles[index % roles.size()])
		fighter.age += age_bonus
		for stat_id in GladiatorScript.STAT_KEYS:
			fighter.stats[stat_id] = clampi(fighter.get_stat(stat_id) + stat_bonus, 20, 95)
		fighter.add_history("Founding gladiator of %s." % house_name)
		fighter.ensure_tactical_defaults()
		scout.roster.append(fighter)
		if index < 4:
			lineup.append(str(fighter.id))
	scout.clear_recruits()
	scout.select_region("rome")
	for fighter in scout.roster:
		_assign_relationship(fighter)
	_sync_tactical_grid()
	_refresh_transfer_market(true)
	_log("Eight founding gladiators answer %s's call." % house_name)
	state_changed.emit()


func start_campaign(custom_house_name: String, budget_id: String, tier_id: String) -> void:
	house_name = _clean_house_name(custom_house_name)
	starting_budget_id = budget_id if BUDGET_PRESETS.has(budget_id) else "standard"
	starting_tier = tier_id if TIER_PRESETS.has(tier_id) else "rookies"
	gold = int(BUDGET_PRESETS[starting_budget_id].get("gold", STARTING_GOLD))
	seed_founding_roster(8, starting_tier)
	_log("%s is founded. Treasury %d gold; %s squad of eight." % [
		house_name,
		gold,
		str(TIER_PRESETS[starting_tier].get("name", "Rookie")),
	])
	state_changed.emit()


func _clean_house_name(value: String) -> String:
	var cleaned := value.strip_edges()
	if cleaned.is_empty():
		cleaned = "Ludus Lanista"
	return cleaned.left(32)


func get_roster() -> Array[Gladiator]:
	return scout.roster


func get_recruits() -> Array[Gladiator]:
	return scout.recruits


func find_gladiator(gladiator_id: String):
	for fighter in scout.roster:
		if str(fighter.id) == gladiator_id:
			return fighter
	return null


func selected_region() -> String:
	return str(scout.selected_region)


func select_region(region_id: String) -> bool:
	if not RegionsData.REGIONS.has(region_id):
		return false
	report_expiry.clear()
	return scout.select_region(region_id)


func scout_batch_range() -> Array:
	return SCOUT_BATCH_RANGE.get(scout_level, SCOUT_BATCH_RANGE[1])


func scout_run_cost() -> int:
	var base := int(SCOUT_RUN_COSTS.get(scout_level, 20))
	return maxi(1, int(round(base * (1.0 - facility_level("scout_hall") * 0.05))))


func scout_upgrade_cost() -> int:
	var next_level := scout_level + 1
	return int(SCOUT_UPGRADE_COSTS.get(next_level, -1))


func upgrade_scout() -> Dictionary:
	if scout_level >= 5:
		return {"ok": false, "message": "The scout network is already at level 5."}
	var cost := scout_upgrade_cost()
	if gold < cost:
		return {"ok": false, "message": "Scout upgrade costs %d gold." % cost}
	gold -= cost
	scout_level += 1
	_log("Scout network upgraded to level %d." % scout_level)
	state_changed.emit()
	return {"ok": true, "message": "Scout network is now level %d." % scout_level}


func _cap_scout_stars(fighter, cap: float) -> void:
	var attempts := 0
	while fighter.star_rating() > cap and attempts < 80:
		var eligible := GladiatorScript.STAT_KEYS.filter(func(stat): return fighter.get_stat(stat) > 20)
		if eligible.is_empty():
			break
		var stat_id: String = eligible[_rng.randi_range(0, eligible.size() - 1)]
		fighter.stats[stat_id] = fighter.get_stat(stat_id) - 1
		attempts += 1
	if fighter.star_rating() > cap:
		fighter.traits.clear()


func scout_region(region_id: String, count: int = 0) -> Array:
	if scout_level <= 0:
		return []
	var run_cost := scout_run_cost()
	if gold < run_cost or not select_region(region_id):
		return []
	gold -= run_cost
	if count <= 0:
		var range_values: Array = scout_batch_range()
		count = _rng.randi_range(int(range_values[0]), int(range_values[1]))
	var batch: Array = scout.scout(count)
	var cap := float(SCOUT_STAR_CAPS.get(scout_level, 2.5))
	for fighter in batch:
		_cap_scout_stars(fighter, cap)
		report_expiry[str(fighter.id)] = day + REPORT_DAYS + facility_level("scout_hall")
	_log("Scouts returned from %s with %d prospects. Run cost: %d gold." % [RegionsData.region_name(region_id), batch.size(), run_cost])
	state_changed.emit()
	return batch


func report_days_left(gladiator) -> int:
	if not report_expiry.has(str(gladiator.id)):
		return 0
	return maxi(0, int(report_expiry[str(gladiator.id)]) - day)


func sign_fee(gladiator) -> int:
	var base := 35 + int(gladiator.stat_total() * 0.24)
	var discount := int(facilities.get("market", 0)) * 0.05
	return maxi(1, int(round(base * (1.0 - discount))))


func sell_value(gladiator) -> int:
	var base := sign_fee(gladiator) * 0.7 + reputation * 3
	return int(round(base * (1.0 + int(facilities.get("market", 0)) * 0.08)))


func facility_level(facility_id: String) -> int:
	return int(facilities.get(facility_id, 0))


func facility_cost(facility_id: String) -> int:
	return FacilitiesData.next_cost(facility_id, facility_level(facility_id))


func upgrade_facility(facility_id: String) -> Dictionary:
	if not FacilitiesData.DEFS.has(facility_id):
		return {"ok": false, "message": "Unknown facility."}
	var level := facility_level(facility_id)
	if level >= FacilitiesData.max_level():
		return {"ok": false, "message": "That facility is already at maximum level."}
	var cost := facility_cost(facility_id)
	if gold < cost:
		return {"ok": false, "message": "Facility upgrade costs %d gold." % cost}
	gold -= cost
	facilities[facility_id] = level + 1
	var def := FacilitiesData.get_def(facility_id)
	_log("%s upgraded to level %d." % [str(def.get("name", facility_id)), level + 1])
	state_changed.emit()
	return {"ok": true, "message": "%s is now level %d." % [str(def.get("name", facility_id)), level + 1]}


func sign_recruit(gladiator) -> Dictionary:
	if gladiator == null or not scout.recruits.has(gladiator):
		return {"ok": false, "message": "That prospect is no longer available."}
	if report_expiry.has(str(gladiator.id)) and day >= int(report_expiry[str(gladiator.id)]):
		scout.discard_recruit(gladiator)
		report_expiry.erase(str(gladiator.id))
		return {"ok": false, "message": "That scout report has expired."}
	var fee := sign_fee(gladiator)
	if gold < fee:
		return {"ok": false, "message": "Not enough gold. Need %d." % fee}
	gold -= fee
	if not scout.recruit(gladiator):
		return {"ok": false, "message": "Signing failed."}
	gladiator.add_history("Signed for %d gold on day %d." % [fee, day])
	report_expiry.erase(str(gladiator.id))
	if lineup.size() < 4 and gladiator.is_available():
		gladiator.ensure_tactical_defaults()
		lineup.append(str(gladiator.id))
		_sync_tactical_grid()
	_assign_relationship(gladiator)
	_log("%s signs with the ludus for %d gold." % [str(gladiator.name), fee])
	state_changed.emit()
	return {"ok": true, "message": "%s joins the camp." % str(gladiator.name), "fee": fee}


func train(gladiator, stat_id: String) -> Dictionary:
	if gladiator == null or not scout.roster.has(gladiator):
		return {"ok": false, "message": "That gladiator is not in the camp."}
	if not stat_id in TRAINING_STATS:
		return {"ok": false, "message": "Unknown training stat."}
	if not gladiator.is_available():
		return {"ok": false, "message": "Too fatigued or injured to train."}
	if gold < TRAIN_COST:
		return {"ok": false, "message": "Training costs %d gold." % TRAIN_COST}
	gold -= TRAIN_COST
	var gain := _rng.randi_range(1, 3) + facility_level("training_yard")
	if gladiator.has_trait("Quick Learner"):
		gain += 1
	gladiator.stats[stat_id] = clampi(gladiator.get_stat(stat_id) + gain, 20, 95)
	gladiator.stats["mor"] = clampi(gladiator.get_stat("mor") + 1, 20, 95)
	var roman := str(gladiator.region) == "rome"
	gladiator.fatigue = clampi(gladiator.fatigue + (16 if roman else 20), 0, 100)
	gladiator.add_history("Trained %s (+%d)." % [stat_id.to_upper(), gain])
	var result := {"ok": true, "gain": gain, "injured": false, "message": "%s gains +%d %s.%s" % [
		str(gladiator.name), gain, stat_id.to_upper(),
		" Rome's discipline eases the strain." if roman else "",
	]}
	var injury_risk := clampf(0.06 + gladiator.fatigue * 0.002 + (100 - gladiator.get_stat("vit")) * 0.001, 0.02, 0.35)
	injury_risk *= 1.0 - facility_level("training_yard") * 0.08
	injury_risk *= gladiator.fatigue_injury_multiplier()
	if roman:
		injury_risk *= 0.7
	injury_risk = clampf(injury_risk, 0.02, 0.85)
	if _rng.randf() < injury_risk:
		var injury_roll := _roll_injury()
		gladiator.add_injury(str(injury_roll.get("name", "Injury")), int(injury_roll.get("days", 2)))
		gladiator.stats["mor"] = clampi(gladiator.get_stat("mor") - 4, 5, 95)
		if _rng.randf() < 0.5:
			gladiator.scars.append("Training scar")
		result["injured"] = true
		result["message"] += " Injury: %s (%d days)." % [
			str(injury_roll.get("name", "Injury")),
			int(injury_roll.get("days", 2)),
		]
	_log(str(result["message"]))
	state_changed.emit()
	return result


func spend_upgrade_point(gladiator, stat_id: String) -> Dictionary:
	if gladiator == null or not scout.roster.has(gladiator):
		return {"ok": false, "message": "That gladiator is not in the camp."}
	if not stat_id in TRAINING_STATS:
		return {"ok": false, "message": "Unknown upgrade path."}
	if gladiator.upgrade_points <= 0:
		return {"ok": false, "message": "No unspent upgrade points."}
	gladiator.upgrade_points -= 1
	gladiator.stats[stat_id] = clampi(gladiator.get_stat(stat_id) + 1, 20, 95)
	gladiator.add_history("Spent an upgrade point on %s." % stat_id.to_upper())
	_log("%s spends an upgrade point on %s." % [str(gladiator.name), stat_id.to_upper()])
	state_changed.emit()
	return {"ok": true, "message": "%s upgrades %s. %d point(s) remain." % [
		str(gladiator.name), stat_id.to_upper(), gladiator.upgrade_points
	]}


func rest(gladiator) -> Dictionary:
	if gladiator == null or not scout.roster.has(gladiator):
		return {"ok": false, "message": "That gladiator is not in the camp."}
	if gold < REST_COST:
		return {"ok": false, "message": "Rest costs %d gold." % REST_COST}
	gold -= REST_COST
	gladiator.fatigue = maxi(0, gladiator.fatigue - 55)
	gladiator.injury_days = maxi(0, gladiator.injury_days - 1 - facility_level("infirmary"))
	gladiator.stats["mor"] = clampi(gladiator.get_stat("mor") + 2, 5, 95)
	gladiator.add_history("Rested and recovered.")
	_log("%s rests. Fatigue %d, recovery %d day(s)." % [str(gladiator.name), gladiator.fatigue, gladiator.injury_days])
	state_changed.emit()
	return {"ok": true, "message": "%s recovers." % str(gladiator.name)}


func advance_day() -> Dictionary:
	day += 1
	_expire_reports()
	_mark_missed_events()
	_ensure_calendar()
	_process_transfer_market()
	for fighter in scout.roster:
		fighter.fatigue = maxi(0, fighter.fatigue - 6)
		if fighter.injury_days > 0:
			fighter.injury_days -= 1
			if fighter.injury_days == 0:
				fighter.add_history("Recovered from injury.")
	var downtime := _trigger_downtime_event()
	_log("%s. No daily upkeep." % date_label(day))
	state_changed.emit()
	return {
		"ok": true,
		"upkeep": 0,
		"paid": true,
		"event": str(downtime.get("text", "")),
		"tone": str(downtime.get("tone", "normal")),
	}


func _trigger_downtime_event() -> Dictionary:
	if scout.roster.is_empty() or _rng.randf() > 0.55:
		return {}
	var roll := _rng.randi_range(0, 5)
	match roll:
		0:
			var gift := _rng.randi_range(15, 40)
			gold += gift
			var text := "A patron sends %d gold to the ludus." % gift
			_log(text)
			return {"text": text, "tone": "success"}
		1:
			var fighter = scout.roster[_rng.randi_range(0, scout.roster.size() - 1)]
			var stat_id := str(GladiatorScript.STAT_KEYS[_rng.randi_range(0, GladiatorScript.STAT_KEYS.size() - 1)])
			fighter.stats[stat_id] = clampi(fighter.get_stat(stat_id) + 1, 20, 95)
			fighter.add_history("A downtime training breakthrough improved %s." % stat_id.to_upper())
			var text := "%s makes a training breakthrough: +1 %s." % [str(fighter.name), stat_id.to_upper()]
			_log(text)
			return {"text": text, "tone": "success"}
		2:
			var fighter = scout.roster[_rng.randi_range(0, scout.roster.size() - 1)]
			fighter.stats["mor"] = clampi(fighter.get_stat("mor") + 4, 5, 95)
			var text := "%s shares a meal with the camp. Morale rises." % str(fighter.name)
			_log(text)
			return {"text": text, "tone": "success"}
		3:
			var fighter = scout.roster[_rng.randi_range(0, scout.roster.size() - 1)]
			fighter.stats["mor"] = clampi(fighter.get_stat("mor") - 3, 5, 95)
			var text := "A petty rivalry unsettles %s." % str(fighter.name)
			_log(text)
			return {"text": text, "tone": "warning"}
		4:
			var injured: Array = []
			for fighter in scout.roster:
				if fighter.injury_days > 0:
					injured.append(fighter)
			if not injured.is_empty():
				var fighter = injured[_rng.randi_range(0, injured.size() - 1)]
				fighter.injury_days = maxi(0, fighter.injury_days - 1)
				var text := "A healer visits %s. Recovery is now %d day(s)." % [str(fighter.name), fighter.injury_days]
				_log(text)
				return {"text": text, "tone": "success"}
		5:
			if not scout.recruits.is_empty():
				var recruit = scout.recruits[_rng.randi_range(0, scout.recruits.size() - 1)]
				var expiry := int(report_expiry.get(str(recruit.id), day + REPORT_DAYS))
				report_expiry[str(recruit.id)] = expiry + 1
				var text := "A scout keeps watch on %s. Their report lasts one day longer." % str(recruit.name)
				_log(text)
				return {"text": text, "tone": "success"}
	var quiet := "A quiet day in the ludus. The fighters recover."
	_log(quiet)
	return {"text": quiet, "tone": "normal"}


func upkeep_cost() -> int:
	return 0


func _roll_injury() -> Dictionary:
	var roll := _rng.randf()
	var pool: Array = MINOR_INJURIES
	var min_days := 2
	var max_days := 3
	if roll >= 0.86:
		pool = SEVERE_INJURIES
		min_days = 7
		max_days = 10
	elif roll >= 0.55:
		pool = MODERATE_INJURIES
		min_days = 4
		max_days = 6
	return {
		"name": str(pool[_rng.randi_range(0, pool.size() - 1)]),
		"days": _rng.randi_range(min_days, max_days),
	}


func release_gladiator(gladiator) -> Dictionary:
	if gladiator == null or not scout.roster.has(gladiator):
		return {"ok": false, "message": "That gladiator is not in the camp."}
	lineup.erase(str(gladiator.id))
	tactical_grid.erase(_slot_for_fighter(str(gladiator.id)))
	transfer_listings.erase(str(gladiator.id))
	transfer_offers = transfer_offers.filter(func(entry): return str(entry.get("fighter_id", "")) != str(gladiator.id))
	scout.dismiss_gladiator(gladiator)
	reputation = maxi(0, reputation - 1)
	_log("%s is released from the ludus." % str(gladiator.name))
	state_changed.emit()
	return {"ok": true, "message": "%s released. Reputation -1." % str(gladiator.name)}


func sell_gladiator(gladiator) -> Dictionary:
	if gladiator == null or not scout.roster.has(gladiator):
		return {"ok": false, "message": "That gladiator is not in the camp."}
	var value := sell_value(gladiator)
	gold += value
	lineup.erase(str(gladiator.id))
	tactical_grid.erase(_slot_for_fighter(str(gladiator.id)))
	transfer_listings.erase(str(gladiator.id))
	transfer_offers = transfer_offers.filter(func(entry): return str(entry.get("fighter_id", "")) != str(gladiator.id))
	scout.dismiss_gladiator(gladiator)
	reputation = maxi(0, reputation - 2)
	_log("%s is sold for %d gold." % [str(gladiator.name), value])
	state_changed.emit()
	return {"ok": true, "message": "%s sold for %d gold. Reputation -2." % [str(gladiator.name), value]}


func toggle_lineup(gladiator) -> Dictionary:
	if gladiator == null or not scout.roster.has(gladiator):
		return {"ok": false, "message": "That gladiator is not in the camp."}
	var fighter_id := str(gladiator.id)
	if lineup.has(fighter_id):
		lineup.erase(fighter_id)
		tactical_grid.erase(_slot_for_fighter(fighter_id))
		state_changed.emit()
		return {"ok": true, "message": "%s leaves the lineup." % str(gladiator.name)}
	if not gladiator.is_available():
		return {"ok": false, "message": "That gladiator is injured or exhausted."}
	if lineup.size() >= 4:
		return {"ok": false, "message": "The lineup already has four fighters."}
	gladiator.ensure_tactical_defaults()
	lineup.append(fighter_id)
	_sync_tactical_grid()
	state_changed.emit()
	return {"ok": true, "message": "%s joins the lineup." % str(gladiator.name)}


func move_lineup(index: int, direction: int) -> Dictionary:
	var target := index + direction
	if index < 0 or index >= lineup.size() or target < 0 or target >= lineup.size():
		return {"ok": false, "message": "That slot cannot move further."}
	var held := lineup[index]
	lineup[index] = lineup[target]
	lineup[target] = held
	state_changed.emit()
	return {"ok": true, "message": "Lineup position changed."}


func lineup_gladiators() -> Array[Gladiator]:
	var result: Array[Gladiator] = []
	for fighter_id in lineup:
		var fighter = find_gladiator(str(fighter_id))
		if fighter != null and fighter.is_available():
			result.append(fighter)
	return result


func _slot_for_fighter(fighter_id: String) -> String:
	for slot in tactical_grid:
		if str(tactical_grid[slot]) == fighter_id:
			return str(slot)
	return ""


func _sync_tactical_grid() -> void:
	tactical_grid.clear()
	var defaults := TacticalData.default_slots()
	for index in lineup.size():
		var fighter = find_gladiator(str(lineup[index]))
		if fighter == null:
			continue
		fighter.ensure_tactical_defaults()
		var slot := str(fighter.tactical_slot)
		if slot.is_empty() or tactical_grid.has(slot) or not slot in TacticalData.SLOTS:
			slot = ""
			for candidate in defaults:
				if not tactical_grid.has(str(candidate)):
					slot = str(candidate)
					break
			if slot.is_empty():
				for candidate in TacticalData.SLOTS:
					if not tactical_grid.has(str(candidate)):
						slot = str(candidate)
						break
		if slot.is_empty():
			continue
		fighter.tactical_slot = slot
		fighter.tactical_role = TacticalData.resolve_role_for_slot(str(fighter.tactical_role), slot, str(fighter.role))
		tactical_grid[slot] = str(fighter.id)


func get_tactical_slots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for slot in TacticalData.SLOTS:
		var fighter_id := str(tactical_grid.get(slot, ""))
		var fighter = find_gladiator(fighter_id)
		result.append({
			"slot": str(slot),
			"row": TacticalData.slot_row(str(slot)),
			"lane": TacticalData.slot_lane(str(slot)),
			"fighter_id": fighter_id,
			"fighter": fighter,
			"name": str(fighter.name) if fighter != null else "",
			"role": fighter.combat_role() if fighter != null else "",
			"class_role": str(fighter.role) if fighter != null else "",
			"fatigue": fighter.fatigue if fighter != null else 0,
			"fatigue_state": fighter.fatigue_state() if fighter != null else "",
		})
	return result


func move_tactical_fighter(fighter_id: String, target_slot: String) -> Dictionary:
	if not target_slot in TacticalData.SLOTS:
		return {"ok": false, "message": "That is not a valid battle slot."}
	if not lineup.has(fighter_id):
		return {"ok": false, "message": "That fighter is not in the starting four."}
	var fighter = find_gladiator(fighter_id)
	if fighter == null:
		return {"ok": false, "message": "That fighter is not in the camp."}
	var old_slot := _slot_for_fighter(fighter_id)
	if old_slot == target_slot:
		return {"ok": true, "message": "Already in that slot."}
	var occupant_id := str(tactical_grid.get(target_slot, ""))
	if not occupant_id.is_empty() and occupant_id != fighter_id:
		var occupant = find_gladiator(occupant_id)
		if occupant != null:
			occupant.tactical_slot = old_slot
			occupant.tactical_role = TacticalData.resolve_role_for_slot(str(occupant.combat_role()), old_slot, str(occupant.role))
			tactical_grid[old_slot] = occupant_id
	elif not old_slot.is_empty():
		tactical_grid.erase(old_slot)
	fighter.tactical_slot = target_slot
	fighter.tactical_role = TacticalData.resolve_role_for_slot(str(fighter.combat_role()), target_slot, str(fighter.role))
	tactical_grid[target_slot] = fighter_id
	state_changed.emit()
	return {"ok": true, "message": "%s moves to %s." % [str(fighter.name), TacticalData.slot_label(target_slot)]}


func put_fighter_in_slot(fighter_id: String, target_slot: String) -> Dictionary:
	if not target_slot in TacticalData.SLOTS:
		return {"ok": false, "message": "Invalid battle slot."}
	var fighter = find_gladiator(fighter_id)
	if fighter == null or not fighter.is_available():
		return {"ok": false, "message": "That fighter is unavailable."}
	if lineup.has(fighter_id):
		return move_tactical_fighter(fighter_id, target_slot)
	var occupant_id := str(tactical_grid.get(target_slot, ""))
	if occupant_id.is_empty() and lineup.size() >= 4:
		return {"ok": false, "message": "The starting four is full. Drop onto an occupied slot to swap."}
	if not occupant_id.is_empty():
		var occupant = find_gladiator(occupant_id)
		lineup.erase(occupant_id)
		tactical_grid.erase(target_slot)
		if occupant != null:
			_log("%s returns to the bench." % str(occupant.name))
	if lineup.size() >= 4:
		return {"ok": false, "message": "The starting four is full."}
	fighter.ensure_tactical_defaults()
	lineup.append(fighter_id)
	fighter.tactical_slot = target_slot
	fighter.tactical_role = TacticalData.resolve_role_for_slot(str(fighter.combat_role()), target_slot, str(fighter.role))
	tactical_grid[target_slot] = fighter_id
	state_changed.emit()
	return {"ok": true, "message": "%s joins the %s slot." % [str(fighter.name), TacticalData.slot_label(target_slot)]}


func bench_tactical_fighter(fighter_id: String) -> Dictionary:
	if not lineup.has(fighter_id):
		return {"ok": false, "message": "That fighter is already on the bench."}
	var fighter = find_gladiator(fighter_id)
	var slot := _slot_for_fighter(fighter_id)
	lineup.erase(fighter_id)
	if not slot.is_empty():
		tactical_grid.erase(slot)
	state_changed.emit()
	return {"ok": true, "message": "%s moves to the bench." % (str(fighter.name) if fighter != null else "Fighter")}


func assign_tactical_role(fighter_id: String, role_id: String) -> Dictionary:
	if not TacticalData.is_valid_role(role_id):
		return {"ok": false, "message": "Unknown tactical role."}
	var fighter = find_gladiator(fighter_id)
	if fighter == null:
		return {"ok": false, "message": "That fighter is not in the camp."}
	var row_id := TacticalData.slot_row(str(fighter.tactical_slot))
	if not role_id in TacticalData.roles_for_row(row_id):
		return {"ok": false, "message": "%s is a %s role; %s is in the %s." % [
			role_id,
			str(TacticalData.get_role(role_id).get("row", "")),
			str(fighter.name),
			row_id,
		]}
	fighter.tactical_role = role_id
	state_changed.emit()
	return {"ok": true, "message": "%s is now a %s." % [str(fighter.name), role_id]}


func set_tactical_posture(plan_id: String) -> Dictionary:
	if not TacticsData.is_valid(plan_id):
		return {"ok": false, "message": "Unknown tactical posture."}
	tactical_posture = plan_id
	state_changed.emit()
	return {"ok": true, "message": "Posture set to %s." % str(TacticsData.get_plan(plan_id).get("name", plan_id))}


func market_value(gladiator) -> int:
	if gladiator == null:
		return 0
	var base: float = 30.0 + gladiator.stat_total() * 1.35 + gladiator.star_rating() * 48.0
	base -= maxi(0, int(gladiator.age) - 29) * 3.0
	base += gladiator.scars.size() * 12.0
	if gladiator.fatigue >= GladiatorScript.FATIGUE_EXHAUSTED_AT:
		base *= 0.78
	elif gladiator.fatigue >= GladiatorScript.FATIGUE_TIRED_AT:
		base *= 0.9
	if not gladiator.alive:
		base = 0.0
	return maxi(1, int(round(base)))


func list_gladiator(gladiator, asking_price: int) -> Dictionary:
	if gladiator == null or not scout.roster.has(gladiator):
		return {"ok": false, "message": "That gladiator is not in the ludus."}
	var fighter_id := str(gladiator.id)
	if lineup.has(fighter_id):
		return {"ok": false, "message": "Remove the fighter from the starting four before listing them."}
	if asking_price <= 0:
		return {"ok": false, "message": "Set a positive asking price."}
	transfer_listings[fighter_id] = {
		"price": asking_price,
		"day": day,
		"market_value": market_value(gladiator),
	}
	_log("%s listed for %d gold." % [str(gladiator.name), asking_price])
	state_changed.emit()
	return {"ok": true, "message": "%s listed for %dG." % [str(gladiator.name), asking_price]}


func unlist_gladiator(gladiator_id: String) -> Dictionary:
	if not transfer_listings.has(gladiator_id):
		return {"ok": false, "message": "That fighter is not listed."}
	transfer_listings.erase(gladiator_id)
	state_changed.emit()
	return {"ok": true, "message": "Listing withdrawn."}


func get_transfer_market() -> Array[Dictionary]:
	return transfer_market


func get_transfer_listings() -> Dictionary:
	return transfer_listings


func get_transfer_offers() -> Array[Dictionary]:
	return transfer_offers


func _refresh_transfer_market(initial: bool = false) -> void:
	transfer_market.clear()
	if rival_houses.is_empty():
		return
	if initial:
		for index in mini(4, rival_houses.size()):
			var house := HousesData.get_house_by_index(index, rival_houses)
			if house["roster"].size() <= HousesData.STARTER_COUNT:
				continue
			var reserve: Dictionary = house["roster"][HousesData.STARTER_COUNT]
			var fighter := HousesData.make_fighter(reserve, "tm%03d" % _market_serial)
			_add_market_fighter(fighter, house, reserve["id"])
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = _rng.randi()
	var market_scout := ScoutManagerScript.new(int(rng.randi()))
	var regions := RegionsData.REGION_ORDER
	for index in 4:
		market_scout.select_region(str(regions[index % regions.size()]))
		var batch := market_scout.scout(1)
		if batch.is_empty():
			continue
		var fighter: Gladiator = batch[0]
		fighter.id = "tm%03d" % _market_serial
		fighter.ensure_tactical_defaults()
		var house := HousesData.get_house_by_index(_market_serial + 1 + index, rival_houses)
		_add_market_fighter(fighter, house)


func _add_market_fighter(fighter: Gladiator, house: Dictionary, reserve_id: String = "") -> void:
	_market_serial += 1
	transfer_market.append({
		"gladiator": fighter,
		"reserve_id": reserve_id,
		"price": market_value(fighter),
		"house_id": house["id"],
		"house_name": house["name"],
		"house_color": house["color"],
	})


func _process_transfer_market() -> void:
	if rival_houses.is_empty():
		return
	for fighter_id in transfer_listings.keys():
		var fighter = find_gladiator(str(fighter_id))
		if fighter == null:
			transfer_listings.erase(fighter_id)
			continue
		if lineup.has(str(fighter_id)):
			continue
		var listing: Dictionary = transfer_listings[fighter_id]
		var price := int(listing.get("price", 1))
		var value := maxi(1, int(listing.get("market_value", market_value(fighter))))
		var ratio := float(price) / float(value)
		if ratio > 1.35:
			continue
		var interest := clampf(1.3 - ratio, 0.08, 0.9) * 0.5
		if _rng.randf() > interest:
			continue
		var already := false
		for offer in transfer_offers:
			if str(offer.get("fighter_id", "")) == str(fighter_id):
				already = true
				break
		if already:
			continue
		var house := HousesData.get_house_by_index(_rng.randi_range(0, rival_houses.size() - 1), rival_houses)
		transfer_offers.append({
			"id": "offer_%03d" % _offer_serial,
			"fighter_id": str(fighter_id),
			"fighter_name": str(fighter.name),
			"price": price,
			"house_id": str(house.get("id", "")),
			"house_name": str(house.get("name", "Rival House")),
			"day": day,
		})
		_offer_serial += 1
		_log("%s offers %d gold for %s." % [str(house.get("name", "A rival")), price, str(fighter.name)])
	if transfer_market.size() < 4 and _rng.randf() < 0.2:
		_refresh_transfer_market()


func accept_transfer_offer(offer_id: String) -> Dictionary:
	for index in transfer_offers.size():
		var offer: Dictionary = transfer_offers[index]
		if str(offer.get("id", "")) != offer_id:
			continue
		var fighter = find_gladiator(str(offer.get("fighter_id", "")))
		if fighter == null:
			transfer_offers.remove_at(index)
			return {"ok": false, "message": "That fighter is no longer in the ludus."}
		var price := int(offer.get("price", 0))
		gold += price
		lineup.erase(str(fighter.id))
		tactical_grid.erase(_slot_for_fighter(str(fighter.id)))
		scout.dismiss_gladiator(fighter)
		transfer_listings.erase(str(fighter.id))
		transfer_offers.remove_at(index)
		_log("%s sold to %s for %d gold." % [str(fighter.name), str(offer.get("house_name", "a rival")), price])
		state_changed.emit()
		return {"ok": true, "message": "%s sold for %dG." % [str(fighter.name), price]}
	return {"ok": false, "message": "That offer is no longer available."}


func reject_transfer_offer(offer_id: String) -> void:
	for index in transfer_offers.size():
		if str(transfer_offers[index].get("id", "")) == offer_id:
			transfer_offers.remove_at(index)
			state_changed.emit()
			return


func rival_reserve_index(house_id: String, reserve_id: String) -> int:
	var roster: Array = get_rival_house(house_id).get("roster", [])
	for index in range(HousesData.STARTER_COUNT, roster.size()):
		if roster[index]["id"] == reserve_id:
			return index
	return -1


func buy_market_gladiator(market_id: String) -> Dictionary:
	for index in transfer_market.size():
		var entry: Dictionary = transfer_market[index]
		var fighter = entry.get("gladiator")
		if fighter == null or str(fighter.id) != market_id:
			continue
		var price := int(entry.get("price", 0))
		if gold < price:
			return {"ok": false, "message": "That transfer costs %d gold." % price}
		var reserve_id: String = entry.get("reserve_id", "")
		if not reserve_id.is_empty():
			var house_id: String = entry["house_id"]
			var reserve_index := rival_reserve_index(house_id, reserve_id)
			if reserve_index < 0:
				return {"ok": false, "message": "That fighter is no longer on the rival roster."}
			get_rival_house(house_id)["roster"].remove_at(reserve_index)
		gold -= price
		transfer_market.remove_at(index)
		fighter.ensure_tactical_defaults()
		fighter.add_history("Signed from %s." % str(entry.get("house_name", "a rival house")))
		scout.roster.append(fighter)
		_assign_relationship(fighter)
		if lineup.size() < 4 and fighter.is_available():
			lineup.append(str(fighter.id))
			_sync_tactical_grid()
		_log("%s joins from %s for %d gold." % [str(fighter.name), str(entry.get("house_name", "a rival")), price])
		state_changed.emit()
		return {"ok": true, "message": "%s joins the ludus." % str(fighter.name)}
	return {"ok": false, "message": "That market fighter is no longer available."}


func validate_lineup() -> Dictionary:
	var available := 0
	var reasons := PackedStringArray()
	var slots := {}
	for id in lineup:
		var fighter: Gladiator = find_gladiator(id)
		if fighter == null:
			reasons.append("A selected fighter has left the roster.")
		elif not fighter.alive:
			reasons.append("%s is deceased." % fighter.name)
		elif fighter.injury_days > 0:
			reasons.append("%s is injured for %d more day(s)." % [fighter.name, fighter.injury_days])
		elif fighter.is_fatigue_blocked():
			reasons.append("%s is too exhausted (%d fatigue)." % [fighter.name, fighter.fatigue])
		else:
			var slot := fighter.tactical_slot
			if slot not in TacticalData.SLOTS or slots.has(slot) or tactical_grid.get(slot) != id or (
					fighter.tactical_role not in TacticalData.roles_for_row(TacticalData.slot_row(slot))):
				reasons.append("Assign %s a valid formation slot and role." % fighter.name)
			else:
				slots[slot] = true
				available += 1
	if available == 4 and lineup.size() == 4:
		return {"ok": true, "message": "Lineup ready."}
	reasons.insert(0, "Lineup needs exactly 4 eligible fighters (%d/4)." % available)
	return {"ok": false, "message": " ".join(reasons)}


func relationship_text(gladiator) -> String:
	var relation: Dictionary = relationships.get(str(gladiator.id), {})
	var ally = find_gladiator(str(relation.get("ally", "")))
	var rival = find_gladiator(str(relation.get("rival", "")))
	var parts: Array[String] = []
	if ally != null:
		parts.append("Ally: " + str(ally.name))
	if rival != null:
		parts.append("Rival: " + str(rival.name))
	if parts.is_empty():
		return "No strong bonds yet."
	var joined := ""
	for part in parts:
		if not joined.is_empty():
			joined += " / "
		joined += part
	return joined


func get_calendar_upcoming(limit: int = 5) -> Array[Dictionary]:
	var upcoming: Array[Dictionary] = []
	for event in calendar:
		if int(event.get("day", 0)) >= day:
			upcoming.append(event)
	upcoming.sort_custom(func(a, b): return int(a.get("day", 0)) < int(b.get("day", 0)))
	if upcoming.size() > limit:
		upcoming = upcoming.slice(0, limit)
	return upcoming


func date_dict_for_day(day_value: int) -> Dictionary:
	var base := int(Time.get_unix_time_from_datetime_dict({
		"year": CALENDAR_YEAR,
		"month": CALENDAR_START_MONTH,
		"day": CALENDAR_START_DAY,
		"hour": 12,
		"minute": 0,
		"second": 0,
	}))
	return Time.get_datetime_dict_from_unix_time(base + (day_value - 1) * 86400)


func short_date_label(day_value: int) -> String:
	var date := date_dict_for_day(day_value)
	return "%s %d" % [str(MONTH_ABBR[int(date.get("month", 1)) - 1]), int(date.get("day", 1))]


func date_label(day_value: int) -> String:
	var date := date_dict_for_day(day_value)
	return "%s %d, %d" % [
		str(MONTH_NAMES[int(date.get("month", 1)) - 1]),
		int(date.get("day", 1)),
		int(date.get("year", CALENDAR_YEAR)),
	]


func month_label(day_value: int) -> String:
	var date := date_dict_for_day(day_value)
	return "%s %d" % [
		str(MONTH_NAMES[int(date.get("month", 1)) - 1]),
		int(date.get("year", CALENDAR_YEAR)),
	]


func event_on_day(target_day: int) -> Dictionary:
	for event in calendar:
		if int(event.get("day", 0)) == target_day:
			return event
	return {}


func month_grid(day_value: int) -> Dictionary:
	var current := date_dict_for_day(day_value)
	var year := int(current.get("year", CALENDAR_YEAR))
	var month := int(current.get("month", 1))
	var first_unix := int(Time.get_unix_time_from_datetime_dict({
		"year": year, "month": month, "day": 1,
		"hour": 12, "minute": 0, "second": 0,
	}))
	var first := Time.get_datetime_dict_from_unix_time(first_unix)
	var start_unix := int(Time.get_unix_time_from_datetime_dict({
		"year": CALENDAR_YEAR,
		"month": CALENDAR_START_MONTH,
		"day": CALENDAR_START_DAY,
		"hour": 12, "minute": 0, "second": 0,
	}))
	return {
		"year": year,
		"month": month,
		"label": month_label(day_value),
		"first_weekday": int(first.get("weekday", 0)),
		"days": _days_in_month(month, year),
		"first_abs_day": 1 + int(round(float(first_unix - start_unix) / 86400.0)),
	}


func _days_in_month(month: int, year: int) -> int:
	var lengths := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	if month == 2 and _is_leap_year(year):
		return 29
	return int(lengths[clampi(month - 1, 0, 11)])


func _is_leap_year(year: int) -> bool:
	return year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)


func find_calendar_event(event_id: String) -> Dictionary:
	for event in calendar:
		if str(event.get("id", "")) == event_id:
			return event
	return {}


func accept_calendar_event(event_id: String) -> Dictionary:
	var event := find_calendar_event(event_id)
	if event.is_empty():
		return {"ok": false, "message": "That arena offer no longer exists."}
	if str(event.get("status", "")) != "scheduled":
		return {"ok": false, "message": "That offer is already %s." % str(event.get("status", ""))}
	if int(event.get("day", 0)) != day:
		return {"ok": false, "message": "Advance to day %d to enter that event." % int(event.get("day", 0))}
	var result := _enter_tournament(int(event.get("tier_index", 0)), event_id)
	if bool(result.get("ok", false)):
		event["status"] = "entered"
		_log("Accepted the day %d %s against %s." % [day, str(event.get("tier_name", "event")), str(event.get("opponent_name", "the challengers"))])
		state_changed.emit()
	return result


func decline_calendar_event(event_id: String) -> Dictionary:
	var event := find_calendar_event(event_id)
	if event.is_empty():
		return {"ok": false, "message": "That arena offer no longer exists."}
	if str(event.get("status", "")) != "scheduled":
		return {"ok": false, "message": "That offer is already %s." % str(event.get("status", ""))}
	if int(event.get("day", 0)) < day:
		return {"ok": false, "message": "That offer has already passed."}
	event["status"] = "declined"
	_log("Declined the day %d %s." % [int(event.get("day", 0)), str(event.get("tier_name", "event"))])
	state_changed.emit()
	return {"ok": true, "message": "Declined the day %d %s." % [int(event.get("day", 0)), str(event.get("tier_name", "event"))]}


func _ensure_calendar() -> void:
	var horizon := day + CALENDAR_LOOKAHEAD
	while _next_calendar_day <= horizon:
		if _next_calendar_day >= day:
			var target_day := _next_calendar_day
			var pattern_index := (target_day - 1) % CALENDAR_TIER_PATTERN.size()
			var tier_index := int(CALENDAR_TIER_PATTERN[pattern_index])
			var tier: Dictionary = TOURNAMENTS[tier_index]
			var house := HousesData.get_house_by_index(_calendar_serial, rival_houses)
			var condition := ArenaData.random_condition(_rng)
			calendar.append({
				"id": "evt_%03d" % _calendar_serial,
				"day": target_day,
				"tier_index": tier_index,
				"tier_name": str(tier.get("name", "")),
				"entry": int(tier.get("entry", 0)),
				"purse": int(tier.get("purse", 0)),
				"house_id": str(house.get("id", "")),
				"house_name": str(house.get("name", "Challengers")),
				"house_color": str(house.get("color", "#d3b16b")),
				"opponent_name": str(house.get("name", "Challengers")),
				"arena": condition,
				"status": "scheduled",
			})
			_calendar_serial += 1
		_next_calendar_day += int(CALENDAR_GAPS[_calendar_gap_index % CALENDAR_GAPS.size()])
		_calendar_gap_index += 1


func _mark_missed_events() -> void:
	for event in calendar:
		if str(event.get("status", "")) == "scheduled" and int(event.get("day", 0)) < day:
			event["status"] = "missed"


func tier_status(index: int) -> Dictionary:
	if index < 0 or index >= TOURNAMENTS.size():
		return {}
	var tier: Dictionary = TOURNAMENTS[index]
	return {
		"index": index,
		"id": str(tier.get("id", "")),
		"name": str(tier.get("name", "")),
		"entry": int(tier.get("entry", 0)),
		"purse": int(tier.get("purse", 0)),
		"rep": int(tier.get("rep", 0)),
		"min_rep": int(tier.get("min_rep", 0)),
		"strength": float(tier.get("strength", 1.0)),
		"blurb": str(tier.get("blurb", "")),
		"unlocked": reputation >= int(tier.get("min_rep", 0)),
	}


func can_enter_tournament(index: int) -> Dictionary:
	if not tournament.is_empty():
		return {"ok": false, "message": "A tournament is already underway."}
	var tier := tier_status(index)
	if tier.is_empty():
		return {"ok": false, "message": "Unknown tournament tier."}
	if not bool(tier.get("unlocked", false)):
		return {"ok": false, "message": "Requires %d reputation." % int(tier.get("min_rep", 0))}
	if gold < int(tier.get("entry", 0)):
		return {"ok": false, "message": "Entry fee is %d gold." % int(tier.get("entry", 0))}
	var lineup_check := validate_lineup()
	if not bool(lineup_check.get("ok", false)):
		return lineup_check
	return {"ok": true, "message": "Tournament entry ready."}


func enter_tournament(index: int) -> Dictionary:
	return _enter_tournament(index, "")


func _enter_tournament(index: int, event_id: String) -> Dictionary:
	if rival_houses.is_empty():
		return {"ok": false, "message": "The initial rival database is unavailable."}
	var check := can_enter_tournament(index)
	if not bool(check.get("ok", false)):
		return check
	var tier: Dictionary = TOURNAMENTS[index]
	var entry := int(tier.get("entry", 0))
	gold -= entry
	tournament = {
		"tier_index": index,
		"tier_name": str(tier.get("name", "")),
		"round": 1,
		"rounds": CHAMPION_ROUNDS,
		"entry_paid": entry,
	}
	if not event_id.is_empty():
		tournament["event_id"] = event_id
	_log("Entered the %s. Entry paid: %d gold." % [str(tier.get("name", "")), entry])
	if not _prepare_pending_match():
		tournament = {}
		gold += entry
		return {"ok": false, "message": "Could not assemble the bracket."}
	state_changed.emit()
	return {"ok": true, "message": "%s begins. Round 1: %s." % [str(tier.get("name", "")), str(pending_match.get("enemy_name", ""))]}


func _prepare_pending_match() -> bool:
	var deployed := lineup_gladiators()
	if tournament.is_empty() or not validate_lineup()["ok"]:
		return false
	var tier_index := int(tournament.get("tier_index", 0))
	var tier: Dictionary = TOURNAMENTS[tier_index]
	var round_number := int(tournament.get("round", 1))
	var strength := float(tier.get("strength", 1.0)) + (round_number - 1) * 0.05
	var event := find_calendar_event(str(tournament.get("event_id", "")))
	var house := get_rival_house(str(event.get("house_id", "")))
	if house.is_empty():
		house = HousesData.get_house_by_index(_enemy_serial + 1, rival_houses)
	if house.is_empty():
		return false
	var condition: Dictionary = event["arena"].duplicate(true) if event.has("arena") else ArenaData.random_condition(_rng)
	var bout_id := "bout_%d" % _enemy_serial
	var enemies := _generate_enemies(house, strength)
	pending_match = {
		"bout_id": bout_id,
		"tier_index": tier_index,
		"tier_name": str(tier.get("name", "")),
		"round": round_number,
		"rounds": CHAMPION_ROUNDS,
		"purse": int(tier.get("purse", 0)),
		"enemy_name": str(house.get("name", "Challengers")),
		"house_id": str(house.get("id", "")),
		"house_name": str(house.get("name", "Challengers")),
		"house_color": str(house.get("color", "#d3b16b")),
		"arena": condition,
		"player": deployed.duplicate(),
		"enemy": enemies,
	}
	return true


func prepare_pending_match() -> Dictionary:
	if tournament.is_empty():
		return {"ok": false, "message": "No tournament is underway."}
	if not _launched_bout_id.is_empty():
		return {"ok": false, "message": "A bout is already underway."}
	var lineup_check := validate_lineup()
	if not lineup_check["ok"]:
		return lineup_check
	if not pending_match.is_empty():
		return {"ok": true, "message": "The next bout is ready."}
	if not _prepare_pending_match():
		return {"ok": false, "message": "Could not assemble the next bout."}
	state_changed.emit()
	return {"ok": true, "message": "Next bout ready: " + str(pending_match.get("enemy_name", ""))}


func can_launch_pending_match() -> Dictionary:
	if not _launched_bout_id.is_empty():
		return {"ok": false, "message": "A bout is already underway."}
	if tournament.is_empty() or pending_match.is_empty():
		return {"ok": false, "message": "No bout is prepared."}
	if pending_match.get("bout_id") != "bout_%d" % (_enemy_serial - 1) or (
			pending_match.get("tier_index") != tournament["tier_index"] or pending_match.get("round") != tournament["round"]):
		return {"ok": false, "message": "The prepared bout does not match this bracket round."}
	var enemies: Array = pending_match.get("enemy", [])
	if enemies.size() != 4:
		return {"ok": false, "message": "The prepared opponent lineup is incomplete."}
	var opponent_ids := {}
	for fighter in enemies:
		if not fighter is Gladiator or not fighter.alive or opponent_ids.has(fighter.id):
			return {"ok": false, "message": "The prepared opponent lineup is unavailable."}
		opponent_ids[fighter.id] = true
	return validate_lineup()


func launch_pending_match() -> Dictionary:
	var check := can_launch_pending_match()
	if not check["ok"]:
		return check
	# Keep the prepared opponent and arena, but take the player lineup at launch.
	pending_match["player"] = lineup_gladiators()
	_launched_bout_id = pending_match["bout_id"]
	return {"ok": true, "bout": pending_match}


func _result_matches_lineup(combat_result: Dictionary) -> bool:
	var entries: Variant = combat_result.get("player")
	if not combat_result.get("player_won") is bool or not entries is Array or entries.size() != 4:
		return false
	var unresolved := {}
	for fighter in pending_match["player"]:
		unresolved[fighter.id] = true
	for entry in entries:
		if not entry is Dictionary or not unresolved.erase(entry.get("id")):
			return false
	var casualties: Variant = combat_result.get("enemy_dead_ids", [])
	if not casualties is Array:
		return false
	var opponents := {}
	for fighter in pending_match["enemy"]:
		opponents[fighter.id] = true
	for id in casualties:
		if not opponents.erase(id):
			return false
	return unresolved.is_empty()


func _generate_enemies(house: Dictionary, strength: float) -> Array[Gladiator]:
	var result: Array[Gladiator] = []
	var roster: Array = house["roster"]
	var multiplier := strength * float(house["strength"])
	for index in HousesData.STARTER_COUNT:
		var enemy := HousesData.make_fighter(roster[index], roster[index]["id"])
		for stat_id in Gladiator.STAT_KEYS:
			enemy.stats[stat_id] = clampi(roundi(enemy.get_stat(stat_id) * multiplier), 5, 96)
		enemy.add_history("Entered the arena circuit with %s." % house["name"])
		result.append(enemy)
	_enemy_serial += 1
	return result


func get_rival_fallen(house_id: String) -> Array:
	return rival_fallen.filter(func(row): return row["house_id"] == house_id)


func _resolve_rival_deaths(house_id: String, dead_ids: Array) -> Dictionary:
	var changes := {"fallen": [], "recruits": []}
	var house := get_rival_house(house_id)
	if dead_ids.is_empty() or house.is_empty():
		return changes
	var roster: Array = house["roster"]
	var deployed: Array = pending_match.get("enemy", [])
	for index in mini(HousesData.STARTER_COUNT, deployed.size()):
		var enemy: Gladiator = deployed[index]
		if enemy.id not in dead_ids:
			continue
		var starter: Dictionary = roster[index]
		# Older prepared bouts used temporary IDs. Match those only when the
		# original fighter at that position also matches the prepared card.
		if enemy.id != starter["id"] and not (enemy.id.begins_with("opp_") and
				enemy.first_name == starter["first_name"] and enemy.last_name == starter["last_name"] and
				enemy.region == starter["region"]):
			continue
		rival_fallen.append({"id": starter["id"], "house_id": house_id, "name": enemy.name,
			"day": day, "cause": "Killed in the arena"})
		changes["fallen"].append(enemy.name)
		_log("%s of %s fell in the arena." % [enemy.name, house["name"]])

		var recruit_scout := ScoutManagerScript.new(_rng.randi_range(1, 2147483647))
		recruit_scout.select_region(house["region"])
		var recruit: Gladiator = recruit_scout.scout(1)[0]
		recruit.id = "rival_circuit_%d_%d" % [_enemy_serial, index]
		recruit.ensure_role_affinity()
		var recruit_row := {
			"id": recruit.id, "first_name": recruit.first_name, "last_name": recruit.last_name,
			"region": recruit.region, "age": recruit.age, "role": recruit.role, "stats": recruit.stats,
			"appearance": recruit.appearance, "traits": recruit.traits, "role_affinity": recruit.role_affinity,
			"tactical_slot": "", "tactical_role": TacticalData.default_role(recruit.role),
		}
		roster.append(recruit_row)
		var replacement: Dictionary = roster.pop_at(HousesData.STARTER_COUNT)
		var replacement_id: String = replacement["id"]
		transfer_market = transfer_market.filter(func(row): return row.get("reserve_id", "") != replacement_id)
		replacement["tactical_slot"] = starter["tactical_slot"]
		replacement["tactical_role"] = TacticalData.resolve_role_for_slot(
			replacement["tactical_role"], replacement["tactical_slot"], replacement["role"])
		roster[index] = replacement
		changes["recruits"].append(recruit.name)
		_log("%s recruited %s." % [house["name"], recruit.name])
	return changes


func resolve_match(bout_id: String, combat_result: Dictionary) -> Dictionary:
	if _settling_bout or bout_id.is_empty() or bout_id != _launched_bout_id or bout_id != pending_match.get("bout_id"):
		return {"ok": false, "message": "This bout is no longer awaiting settlement."}
	if not _result_matches_lineup(combat_result):
		return {"ok": false, "message": "The combat result does not match the launched lineup."}
	_settling_bout = true
	var won := bool(combat_result.get("player_won", false))
	var event_id := str(tournament.get("event_id", ""))
	var opponent_house_id := str(pending_match.get("house_id", ""))
	var rival_changes := _resolve_rival_deaths(opponent_house_id, combat_result.get("enemy_dead_ids", []))
	var opponent_house_name := str(pending_match.get("house_name", combat_result.get("enemy_name", "")))
	var arena: Dictionary = pending_match.get("arena", {})
	var rivalry_before := 0
	if house_records.has(opponent_house_id):
		rivalry_before = int(house_records[opponent_house_id].get("rivalry", 0))
	var player_entries: Array = combat_result.get("player", [])
	var dead_names: Array[String] = []
	var dead_fighters: Array = []
	var exp_report: Array[String] = []
	var injury_report: Array[String] = []
	for entry in player_entries:
		var fighter = find_gladiator(str(entry.get("id", "")))
		if fighter == null:
			continue
		fighter.fights += 1
		fighter.kills += int(entry.get("kills", 0))
		var fatigue_before: int = int(fighter.fatigue)
		var match_fatigue := 30 + int(entry.get("damage", 0)) / 12
		if fatigue_before >= GladiatorScript.FATIGUE_TIRED_AT:
			match_fatigue += 8
		fighter.fatigue = clampi(fighter.fatigue + match_fatigue, 0, 100)
		fighter.stats["mor"] = clampi(fighter.get_stat("mor") - fighter.fatigue_morale_loss(), 5, 95)
		var exp_gain := 20 + int(int(entry.get("damage", 0)) / 8) + int(entry.get("hits", 0)) * 2 + int(entry.get("kills", 0)) * 30 + (15 if won else 5)
		var points_gained: int = fighter.gain_exp(exp_gain)
		exp_report.append("%s +%d EXP" % [str(fighter.name), exp_gain])
		if points_gained > 0:
			_log("%s earned %d EXP and %d upgrade point(s)." % [str(fighter.name), exp_gain, points_gained])
		if won:
			fighter.wins += 1
			fighter.stats["mor"] = clampi(fighter.get_stat("mor") + 3, 5, 95)
			fighter.add_history("Won a bracket bout on %s." % date_label(day))
		else:
			fighter.losses += 1
			fighter.stats["mor"] = clampi(fighter.get_stat("mor") - 3, 5, 95)
			fighter.add_history("Lost a bracket bout on %s." % date_label(day))
		if not bool(entry.get("alive", true)):
			fighter.alive = false
			fighter.add_history("Fell in the arena.")
			dead_names.append(str(fighter.name))
			dead_fighters.append(fighter)
			_record_fallen(fighter, "Killed in the arena")
			lineup.erase(str(fighter.id))
			tactical_grid.erase(_slot_for_fighter(str(fighter.id)))
			scout.dismiss_gladiator(fighter)
			continue
		var hp_ratio := float(entry.get("hp", 0)) / maxf(float(entry.get("max_hp", 1)), 1.0)
		var fatigue_threshold_bonus := 0.15 if fighter.fatigue >= GladiatorScript.FATIGUE_EXHAUSTED_AT else 0.0
		var role_injury_mult := 1.0
		if fighter.combat_role() == "Interceptor":
			role_injury_mult = 1.25
		elif fighter.combat_role() == "Aegis":
			role_injury_mult = 1.2
		if hp_ratio < 0.35 + fatigue_threshold_bonus and _rng.randf() < minf(0.9, 0.4 * fighter.fatigue_injury_multiplier() * role_injury_mult):
			var injury_roll := _roll_injury()
			var injury_name := str(injury_roll.get("name", "Injury"))
			var injury_days := int(injury_roll.get("days", 2))
			fighter.add_injury(injury_name, injury_days)
			injury_report.append("%s: %s (%d days)" % [str(fighter.name), injury_name, injury_days])
			if _rng.randf() < 0.45:
				fighter.scars.append("Arena scar")
	# Live formation changes are applied to the shared gladiators by combat.
	_sync_tactical_grid()
	_apply_locker_room_aftermath(dead_fighters, won)

	var summary := {
		"ok": true,
		"bout_id": bout_id,
		"won": won,
		"enemy_name": str(combat_result.get("enemy_name", "")),
		"intensity": int(combat_result.get("intensity", 0)),
		"rounds": int(combat_result.get("rounds", 0)),
		"outcome": str(combat_result.get("outcome", "")),
		"dead": dead_names,
		"exp_gains": exp_report,
		"injuries": injury_report,
		"house_id": opponent_house_id,
		"house_name": opponent_house_name,
		"arena_name": str(arena.get("name", "")),
		"arena_description": str(arena.get("description", "")),
		"purse": 0,
		"champion": false,
		"message": "",
	}
	if won:
		_handle_tournament_win(summary)
	else:
		reputation = maxi(0, reputation - 1)
		var outcome := str(combat_result.get("outcome", "defeat"))
		var suffix := "The crowd spared them." if outcome == "surrender_spared" else "The bracket is over."
		summary["message"] = "Defeat against %s. %s" % [str(summary["enemy_name"]), suffix]
		tournament = {}
		pending_match = {}
		_log(str(summary["message"]))
	if won and rivalry_before >= 2:
		var grudge_bonus := rivalry_before * 4
		gold += grudge_bonus
		summary["purse"] = int(summary.get("purse", 0)) + grudge_bonus
		summary["grudge_bonus"] = grudge_bonus
		summary["message"] = str(summary.get("message", "")) + " Rivalry purse: +%dG." % grudge_bonus
		_log("Rivalry with %s pays a %d gold grudge purse." % [opponent_house_name, grudge_bonus])
	if not event_id.is_empty():
		var event := find_calendar_event(event_id)
		if not event.is_empty():
			if won and bool(summary.get("champion", false)):
				event["status"] = "completed"
			elif not won:
				event["status"] = "failed"
	_apply_circuit_result(opponent_house_id, won)
	summary["circuit_record"] = circuit_record_text()
	summary["circuit_points"] = int(circuit.get("points", 0))
	var standings := get_circuit_standings()
	for row in standings:
		if bool(row.get("is_player", false)):
			summary["circuit_rank"] = int(row.get("rank", 1))
			break
	match_history.append({
		"bout_id": bout_id,
		"day": day,
		"enemy": opponent_house_name,
		"won": won,
		"intensity": int(summary["intensity"]),
		"deaths": dead_names.duplicate(),
		"purse": int(summary["purse"]),
		"debrief": BoutDebrief.build(combat_result, summary, rival_changes),
	})
	var downtime: Dictionary = advance_day()
	if not str(downtime.get("event", "")).is_empty():
		summary["downtime_event"] = str(downtime.get("event", ""))
	last_match_summary = summary.duplicate(true)
	_launched_bout_id = ""
	_settling_bout = false
	state_changed.emit()
	return summary


func _handle_tournament_win(summary: Dictionary) -> void:
	if tournament.is_empty():
		summary["message"] = "Victory against %s." % str(summary["enemy_name"])
		return
	var tier_index := int(tournament.get("tier_index", 0))
	var tier: Dictionary = TOURNAMENTS[tier_index]
	var round_number := int(tournament.get("round", 1))
	var round_purse := int(int(tier.get("purse", 0)) / 4)
	gold += round_purse
	reputation += int(tier.get("rep", 1))
	summary["purse"] = round_purse
	if round_number >= CHAMPION_ROUNDS:
		var champion_bonus := int(tier.get("purse", 0))
		gold += champion_bonus
		summary["purse"] = round_purse + champion_bonus
		summary["champion"] = true
		championships += 1
		summary["message"] = "%s champions! Purse: %d gold." % [str(tier.get("name", "")), int(summary["purse"])]
		tournament = {}
		pending_match = {}
	else:
		tournament["round"] = round_number + 1
		pending_match = {}
		var next_prepared := _prepare_pending_match()
		if next_prepared:
			summary["message"] = "Victory against %s. %d gold. Round %d awaits: %s." % [
				str(summary["enemy_name"]),
				round_purse,
				int(tournament.get("round", 2)),
				str(pending_match.get("enemy_name", "")),
			]
		else:
			summary["message"] = "Victory against %s. %d gold. Round %d needs four healthy fighters in the lineup." % [
				str(summary["enemy_name"]),
				round_purse,
				int(tournament.get("round", 2)),
			]
	_log(str(summary["message"]))


func _apply_locker_room_aftermath(dead_fighters: Array, won: bool) -> void:
	for fighter in scout.roster:
		var morale_delta := 2 if won else -2
		for lost in dead_fighters:
			var relation: Dictionary = relationships.get(str(fighter.id), {})
			if str(relation.get("ally", "")) == str(lost.id):
				morale_delta -= 6
			elif str(relation.get("rival", "")) == str(lost.id):
				morale_delta -= 1
			else:
				morale_delta -= 4
			fighter.add_history("Mourned %s." % str(lost.name))
		fighter.stats["mor"] = clampi(fighter.get_stat("mor") + morale_delta, 5, 95)


func _record_fallen(fighter, cause: String) -> void:
	memorial.append({
		"name": str(fighter.name),
		"role": str(fighter.role),
		"region": RegionsData.region_name(str(fighter.region)),
		"wins": fighter.wins,
		"kills": fighter.kills,
		"day": day,
		"cause": cause,
	})


func _find_by_name(gladiator_name: String):
	for fighter in scout.roster:
		if str(fighter.name) == gladiator_name:
			return fighter
	return null


func _assign_relationship(gladiator) -> void:
	if str(gladiator.id) in relationships or scout.roster.size() < 2:
		return
	var others: Array = []
	for fighter in scout.roster:
		if str(fighter.id) != str(gladiator.id):
			others.append(fighter)
	if others.is_empty():
		return
	var ally = others[_rng.randi_range(0, others.size() - 1)]
	var rivals: Array = others.filter(func(item): return item != ally)
	var rival = null
	if not rivals.is_empty():
		rival = rivals[_rng.randi_range(0, rivals.size() - 1)]
	relationships[str(gladiator.id)] = {
		"ally": str(ally.id),
		"rival": str(rival.id) if rival != null else "",
	}


func _expire_reports() -> void:
	var expired: Array = []
	for fighter in scout.recruits.duplicate():
		var expiry := int(report_expiry.get(str(fighter.id), day + REPORT_DAYS))
		if day >= expiry:
			expired.append(fighter)
	for fighter in expired:
		scout.discard_recruit(fighter)
		report_expiry.erase(str(fighter.id))
		_log("%s's scout report expires." % str(fighter.name))


func recent_log(count: int = 6) -> Array[String]:
	var start := maxi(0, log_entries.size() - count)
	return log_entries.slice(start)


func _log(text: String) -> void:
	var line := "[%s] %s" % [date_label(day), text]
	log_entries.append(line)
	if log_entries.size() > 80:
		log_entries.pop_front()
	log_added.emit(line)


func _on_scout_changed() -> void:
	state_changed.emit()
