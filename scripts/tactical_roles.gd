class_name TacticalRoles
extends RefCounted

## The 3x3 battle grid and the nine tactical roles layered over the
## gladiator's background class. Slots are row_lane strings.

const ROWS := ["frontline", "midfield", "backline"]
const LANES := ["left", "center", "right"]
const SLOTS := [
	"frontline_left", "frontline_center", "frontline_right",
	"midfield_left", "midfield_center", "midfield_right",
	"backline_left", "backline_center", "backline_right",
]
const ROW_LABELS := {"frontline": "Frontline", "midfield": "Midfield", "backline": "Backline"}
const LANE_LABELS := {"left": "Left", "center": "Center", "right": "Right"}
const POSITION_BY_ROW := {"frontline": "Front", "midfield": "Mid", "backline": "Back"}

const ROLES := {
	"Breaker": {
		"row": "frontline",
		"summary": "Heavy front-line pressure and guard penetration.",
		"upside": "Armor-piercing hits and heavy damage.",
		"downside": "Easier to counter-hit and more vulnerable to crits.",
		"damage": 1.2, "guard_pen": 0.24, "incoming_crit": 0.08, "hit": -0.02,
	},
	"Bulwark": {
		"row": "frontline",
		"summary": "A wall that absorbs frontal pressure.",
		"upside": "Strong frontal mitigation and hold resilience.",
		"downside": "Slower initiative and exposed when flanked.",
		"incoming_damage": -0.2, "flank_vulnerability": 0.12, "hit": -0.03, "initiative": -0.04,
	},
	"Interceptor": {
		"row": "frontline",
		"summary": "Steps into attacks meant for allies.",
		"upside": "High chance to intercept blows for nearby or wounded allies.",
		"downside": "Absorbs concentrated impact; higher guard-break and injury risk.",
		"intercept": 0.32, "incoming_damage": -0.04, "guard_break": 0.15,
	},
	"Duelist": {
		"row": "midfield",
		"summary": "A precise one-on-one killer.",
		"upside": "Strong accuracy and dueling damage.",
		"downside": "Tunnel vision is easier to flank from adjacent lanes.",
		"hit": 0.06, "damage": 1.08, "flank_vulnerability": 0.1,
	},
	"Flanker": {
		"row": "midfield",
		"summary": "Circles the line to strike exposed targets.",
		"upside": "Bypasses frontliners and hits exposed mid/backline targets.",
		"downside": "Weak frontal defense when caught out of position.",
		"backline_pressure": 0.25, "damage": 1.06, "incoming_damage": 0.12, "flank_vulnerability": 0.08,
	},
	"Skirmisher": {
		"row": "midfield",
		"summary": "Breaks timing and guard stability.",
		"upside": "Disrupts enemy accuracy and strips guard.",
		"downside": "Lower base damage and punished if the strike is dodged.",
		"damage": 0.86, "disrupt": 0.45, "guard_pen": 0.12, "punish": 0.12,
	},
	"Aegis": {
		"row": "backline",
		"summary": "Shields wounded teammates from the rear.",
		"upside": "High chance to cover wounded or threatened allies.",
		"downside": "Rapid HP attrition and elevated injury accumulation.",
		"cover": 0.34, "incoming_damage": 0.06, "injury_risk": 0.2,
	},
	"Marksman": {
		"row": "backline",
		"summary": "Precision fire from the rear.",
		"upside": "High crit and finishing damage against exposed targets.",
		"downside": "Severe close-quarters penalty when the line collapses.",
		"crit": 0.1, "damage": 1.06, "backline_damage": 1.18, "close_penalty": 0.18,
	},
	"Warden": {
		"row": "backline",
		"summary": "Anchors the rear and steadies the line.",
		"upside": "Prevents backline breakthroughs and stabilizes morale.",
		"downside": "Low offensive pressure and poor pursuit.",
		"backline_guard": 0.25, "damage": 0.82, "team_guard": 0.03, "initiative": -0.03,
	},
}

const CLASS_DEFAULTS := {
	"Iron Wall": "Bulwark",
	"Reaper": "Breaker",
	"Viper": "Duelist",
	"Harrier": "Flanker",
}


static func is_valid_role(role_id: String) -> bool:
	return ROLES.has(role_id)


static func get_role(role_id: String) -> Dictionary:
	return ROLES.get(role_id, ROLES["Duelist"]).duplicate(true)


static func default_role(class_role: String) -> String:
	return str(CLASS_DEFAULTS.get(class_role, "Duelist"))


static func slot_row(slot: String) -> String:
	var parts := slot.split("_")
	return str(parts[0]) if not parts.is_empty() else "frontline"


static func slot_lane(slot: String) -> String:
	var parts := slot.split("_")
	return str(parts[1]) if parts.size() > 1 else "center"


static func slot_label(slot: String) -> String:
	return "%s / %s" % [ROW_LABELS.get(slot_row(slot), "Frontline"), LANE_LABELS.get(slot_lane(slot), "Center")]


static func slot_short(slot: String) -> String:
	var row_short := {"frontline": "FRONT", "midfield": "MID", "backline": "BACK"}
	return "%s-%s" % [str(row_short.get(slot_row(slot), "FRONT")), slot_lane(slot).left(1).to_upper()]


static func default_slots() -> Array[String]:
	return ["frontline_center", "frontline_left", "midfield_center", "backline_center"]


static func roles_for_row(row_id: String) -> Array[String]:
	var result: Array[String] = []
	for role_id in ROLES:
		if str(ROLES[role_id].get("row", "")) == row_id:
			result.append(role_id)
	result.sort()
	return result


static func resolve_role_for_slot(role_id: String, slot: String, class_role: String = "") -> String:
	var row_id := slot_row(slot)
	var valid := roles_for_row(row_id)
	if role_id in valid:
		return role_id
	var preferred := default_role(class_role)
	if preferred in valid:
		return preferred
	return str(valid[0]) if not valid.is_empty() else "Duelist"


static func role_tooltip(role_id: String) -> String:
	var data := get_role(role_id)
	return "%s\n%s\nUP: %s\nDOWN: %s" % [
		role_id,
		str(data.get("summary", "")),
		str(data.get("upside", "")),
		str(data.get("downside", "")),
	]
