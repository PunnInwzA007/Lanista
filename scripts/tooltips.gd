class_name LanistaTooltips
extends RefCounted

## Plain-language rules text shared by camp, scouting, and match surfaces.

const STAT_INFO := {
	"str": "STR — Power. Raises damage dealt and contributes to maximum health.",
	"agi": "AGI — Speed. Improves hit chance, evasion, initiative, and crit chance.",
	"vit": "VIT — Toughness. Raises maximum health and blunts incoming damage.",
	"skl": "SKL — Technique. Improves hit, crit, and weapon damage.",
	"mor": "MOR — Morale. Improves hit chance and the chance of role/trait peak plays.",
}
const ROLE_INFO := {
	"Iron Wall": "IRON WALL — Front-line anchor. Raises guard, can intercept blows aimed at back ranks, and trades damage for survival.",
	"Reaper": "REAPER — Finisher. Prefers wounded targets and deals the highest damage, with a strong crit profile.",
	"Viper": "VIPER — Back-line threat. Accurate, agile, crit-hungry, and applies bleeding pressure.",
	"Harrier": "HARRIER — Back-line hunter. Fast, reliable, and especially dangerous when striking Mid or Back positions.",
}
const POSITION_INFO := {
	"FRONT": "FRONT — Melee pressure. Easier to hit, but takes and deals more direct damage.",
	"MID": "MID — Balanced position. No strong bonuses or penalties.",
	"BACK": "BACK — Protected position. Harder to hit, but deals slightly less damage.",
}
const QUIET_BEATS := [
	"The crowd settles into a low murmur.",
	"Dust drifts across the sand. Weapons circle.",
	"A shield scrapes stone. Both sides breathe.",
	"Silence hangs for a heartbeat before the next exchange.",
	"The lanista watches. The mob waits.",
]


static func stat(stat_id: String) -> String:
	return str(STAT_INFO.get(stat_id.to_lower(), "%s — combat stat." % stat_id.to_upper()))


static func role(role_name: String) -> String:
	return str(ROLE_INFO.get(role_name, "Role: %s" % role_name))


static func position(position_name: String) -> String:
	return str(POSITION_INFO.get(position_name.to_upper(), "Position in the four-fighter formation."))


static func intensity() -> String:
	return "INTENSITY — Crowd bloodlust from 0 to 100. Big hits, crits, peak plays, and deaths raise it. High intensity makes the mob hungrier: when you Surrender, Thumb Down becomes more likely and Thumb Up less likely."


static func surrender() -> String:
	return "SURRENDER — Ends the match as a loss. Intensity decides the crowd: Thumb Up spares all four deployed fighters; Thumb Down kills all four. A normal defeat never rolls the thumb."


static func pace() -> String:
	return "SPEED — x0 freezes the live match and round gauge until another speed is selected. x1 is normal, x2/x5/x10 accelerate the round simulation and cinematic beats. The active speed button stays highlighted."


static func calendar() -> String:
	return "CALENDAR — Scheduled arena offers. Enter today's event, decline it, or advance the day to find the next bout. Past unplayed offers are marked missed."


static func fighter(gladiator) -> String:
	if gladiator == null:
		return "No fighter selected."
	var lines: Array[String] = [
		"%s — %s, age %d  /  %s" % [str(gladiator.name), str(gladiator.role), gladiator.age, gladiator.star_text()],
		role(str(gladiator.role)),
		gladiator.personal_line(),
		"Quirk: " + str(gladiator.personal_info.get("quirk", "None")),
		_stat_line(gladiator.stats),
		"EXP %d/100 / unspent upgrade points %d" % [gladiator.exp, gladiator.upgrade_points],
		"Tactical role: %s  /  Slot: %s" % [gladiator.combat_role(), TacticalRoles.slot_label(str(gladiator.tactical_slot))],
		TacticalRoles.role_tooltip(gladiator.combat_role()),
		"Affinities: " + gladiator.role_affinity_text(),
		"Fatigue %d — %s / Morale %d / Recovery %d day(s)" % [gladiator.fatigue, gladiator.fatigue_badge(), gladiator.get_stat("mor"), gladiator.injury_days],
		gladiator.fatigue_penalty_text(),
		"Condition: %s" % ("READY" if gladiator.is_available() else "UNAVAILABLE — REST REQUIRED"),
	]
	var perk: String = str(gladiator.region_perk_text())
	if not perk.is_empty():
		lines.append(perk)
	if not gladiator.injuries.is_empty():
		lines.append("Injuries: " + ", ".join(PackedStringArray(gladiator.injuries)))
	if not gladiator.traits.is_empty():
		lines.append("Traits: " + ", ".join(PackedStringArray(gladiator.traits)))
	return "\n".join(PackedStringArray(lines))


static func match_fighter(entry: Dictionary) -> String:
	var role_name := str(entry.get("role", ""))
	var stats: Dictionary = entry.get("stats", {})
	var lines: Array[String] = [
		"%s — %s, age %d  /  %.1f★" % [str(entry.get("name", "")), role_name, int(entry.get("age", 0)), float(entry.get("stars", 0.5))],
		role(role_name),
		position(str(entry.get("position", ""))),
		_stat_line(stats),
		"Current health: %d / %d" % [int(entry.get("hp", 0)), int(entry.get("max_hp", 0))],
		"Tactical role: %s  /  Lane: %s" % [str(entry.get("tactical_role", "")), str(entry.get("lane", ""))],
		TacticalRoles.role_tooltip(str(entry.get("tactical_role", ""))),
		"Role affinity: %d / 5" % int(entry.get("affinity", 1)),
		"Fatigue: %d — %s" % [int(entry.get("fatigue", 0)), str(entry.get("fatigue_penalty", "Fresh — no fatigue penalty."))],
	]
	var personal: Dictionary = entry.get("personal_info", {})
	if not personal.is_empty():
		lines.append("%s. Formerly %s." % [str(personal.get("origin", "Unknown")), str(personal.get("background", "unknown")).to_lower()])
		lines.append("Temperament: %s / Quirk: %s" % [str(personal.get("temperament", "Steady")), str(personal.get("quirk", "None"))])
	var traits: Array = entry.get("traits", [])
	if not traits.is_empty():
		lines.append("Traits: " + ", ".join(PackedStringArray(traits)))
	if str(entry.get("region", "")) == "rome":
		lines.append("DISCIPLINED FORMATION — +5% hit and -5% incoming with 2+ Romans standing.")
	return "\n".join(PackedStringArray(lines))


static func _stat_line(stats: Dictionary) -> String:
	return "STR %d (damage/health)  AGI %d (hit/evade)  VIT %d (health/guard)\nSKL %d (hit/crit)  MOR %d (composure/peak plays)" % [
		int(stats.get("str", 0)),
		int(stats.get("agi", 0)),
		int(stats.get("vit", 0)),
		int(stats.get("skl", 0)),
		int(stats.get("mor", 0)),
	]
