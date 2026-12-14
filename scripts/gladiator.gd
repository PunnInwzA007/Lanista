class_name Gladiator
extends Resource

## A single recruit or camp member. Appearance keys are region-locked IDs
## resolved through data/regions.gd.

const ROLES := ["Iron Wall", "Reaper", "Viper", "Harrier"]
const STAT_KEYS := ["str", "agi", "vit", "skl", "mor"]
const FATIGUE_TIRED_AT := 35
const FATIGUE_EXHAUSTED_AT := 70
const FATIGUE_BLOCK_AT := 90
const STAR_WEIGHTS := {
	"Iron Wall": {"str": 0.22, "agi": 0.08, "vit": 0.36, "skl": 0.16, "mor": 0.18},
	"Reaper": {"str": 0.30, "agi": 0.16, "vit": 0.16, "skl": 0.24, "mor": 0.14},
	"Viper": {"str": 0.12, "agi": 0.30, "vit": 0.12, "skl": 0.30, "mor": 0.16},
	"Harrier": {"str": 0.16, "agi": 0.30, "vit": 0.16, "skl": 0.18, "mor": 0.20},
}

@export var id: String = ""
@export var name: String = ""
@export var first_name: String = ""
@export var last_name: String = ""
@export var region: String = ""
@export var age: int = 0
@export var personal_info: Dictionary = {}
@export var appearance: Dictionary = {}
@export var role: String = "Viper"
@export var tactical_role: String = ""
@export var tactical_slot: String = ""
@export var role_affinity: Dictionary = {}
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
	return alive and injury_days <= 0 and fatigue < FATIGUE_BLOCK_AT


func is_fatigue_blocked() -> bool:
	return fatigue >= FATIGUE_BLOCK_AT


func fatigue_state() -> String:
	if fatigue >= FATIGUE_EXHAUSTED_AT:
		return "Exhausted"
	if fatigue >= FATIGUE_TIRED_AT:
		return "Tired"
	return "Fresh"


func fatigue_badge() -> String:
	return fatigue_state().to_upper()


func fatigue_accuracy_penalty() -> float:
	match fatigue_state():
		"Exhausted":
			return 0.12
		"Tired":
			return 0.05
	return 0.0


func fatigue_evasion_penalty() -> float:
	match fatigue_state():
		"Exhausted":
			return 0.08
		"Tired":
			return 0.03
	return 0.0


func fatigue_damage_multiplier() -> float:
	match fatigue_state():
		"Exhausted":
			return 0.72
		"Tired":
			return 0.9
	return 1.0


func fatigue_injury_multiplier() -> float:
	match fatigue_state():
		"Exhausted":
			return 2.5
		"Tired":
			return 1.55
	return 1.0


func fatigue_morale_loss() -> int:
	match fatigue_state():
		"Exhausted":
			return 5
		"Tired":
			return 2
	return 0


func fatigue_penalty_text() -> String:
	match fatigue_state():
		"Exhausted":
			if is_fatigue_blocked():
				return "EXHAUSTED — deployment blocked. Rest or rotate before the next bout."
			return "EXHAUSTED — -12% accuracy, -8% evasion, -28% damage, +150% injury risk."
		"Tired":
			return "TIRED — -5% accuracy, -3% evasion, -10% damage, +55% injury risk."
	return "FRESH — no fatigue penalty."


func combat_role() -> String:
	if not tactical_role.is_empty():
		return tactical_role
	return TacticalRoles.default_role(role)


func ensure_tactical_defaults() -> void:
	if tactical_role.is_empty():
		tactical_role = TacticalRoles.default_role(role)
	if tactical_slot.is_empty():
		tactical_slot = "frontline_center"
	ensure_role_affinity()
	tactical_role = TacticalRoles.resolve_role_for_slot(tactical_role, tactical_slot, role)


func ensure_role_affinity() -> void:
	if role_affinity.size() >= TacticalRoles.ROLES.size():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = abs(hash("%s|%s|%s|%d" % [id, first_name, last_name, age]))
	var default_role := TacticalRoles.default_role(role)
	var default_row := str(TacticalRoles.get_role(default_role).get("row", "frontline"))
	for role_id in TacticalRoles.ROLES:
		var role_data: Dictionary = TacticalRoles.get_role(str(role_id))
		var score := 1 + rng.randi_range(0, 3)
		if str(role_id) == default_role:
			score += 1
		if str(role_data.get("row", "")) == default_row:
			score += 1
		if str(role_data.get("row", "")) == "frontline" and get_stat("str") >= 55:
			score += 1
		if str(role_data.get("row", "")) == "midfield" and get_stat("agi") >= 55:
			score += 1
		if str(role_data.get("row", "")) == "backline" and get_stat("skl") >= 55:
			score += 1
		role_affinity[str(role_id)] = clampi(score, 1, 5)
	var values: Array = role_affinity.values()
	values.sort()
	if values.is_empty():
		return
	if int(values[values.size() - 1]) < 5:
		var best := TacticalRoles.default_role(role)
		role_affinity[best] = 5


func role_affinity_for(role_id: String) -> int:
	ensure_role_affinity()
	return int(role_affinity.get(role_id, 1))


func role_affinity_stars(role_id: String) -> String:
	var value := role_affinity_for(role_id)
	return "★".repeat(value) + "☆".repeat(5 - value)


func role_affinity_text() -> String:
	ensure_role_affinity()
	var parts: Array[String] = []
	for role_id in TacticalRoles.ROLES:
		parts.append("%s %s" % [str(role_id), role_affinity_stars(str(role_id))])
	return " / ".join(parts)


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


func star_rating() -> float:
	var weights: Dictionary = STAR_WEIGHTS.get(role, STAR_WEIGHTS["Viper"])
	var score := 0.0
	var total_weight := 0.0
	for stat_id in STAT_KEYS:
		var weight := float(weights.get(stat_id, 0.2))
		score += get_stat(stat_id) * weight
		total_weight += weight
	if total_weight > 0.0:
		score /= total_weight
	var normalized := clampf((score - 20.0) / 75.0, 0.0, 1.0)
	var stars := 0.5 + normalized * 4.5
	var lore_bonus := traits.size() * 0.12
	if not scars.is_empty():
		lore_bonus += 0.1
	lore_bonus += minf(wins * 0.05, 0.4)
	if region == "rome":
		lore_bonus += 0.1
	stars = clampf(stars + lore_bonus, 0.5, 5.0)
	return snappedf(stars, 0.5)


func star_text() -> String:
	return "%.1f★" % star_rating()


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
