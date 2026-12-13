class_name LudusFacilities
extends RefCounted

## Permanent camp upgrades. Levels run 0..3.

const ORDER := ["training_yard", "infirmary", "scout_hall", "market"]

const DEFS := {
	"training_yard": {
		"name": "Training Yard",
		"costs": [120, 260, 480],
		"effect": "Each level adds +1 training gain and reduces training injury risk by 8%.",
	},
	"infirmary": {
		"name": "Infirmary",
		"costs": [140, 300, 520],
		"effect": "Each level adds one extra recovery day to Rest.",
	},
	"scout_hall": {
		"name": "Scout Hall",
		"costs": [100, 220, 420],
		"effect": "Each level extends fresh scout reports by 1 day and improves scout reach.",
	},
	"market": {
		"name": "Market Contacts",
		"costs": [110, 240, 460],
		"effect": "Each level reduces sign fees by 5% and raises sell prices by 8%.",
	},
}


static func get_def(facility_id: String) -> Dictionary:
	return DEFS.get(facility_id, {})


static func max_level() -> int:
	return 3


static func next_cost(facility_id: String, level: int) -> int:
	var def := get_def(facility_id)
	var costs: Array = def.get("costs", [])
	if level < 0 or level >= costs.size():
		return -1
	return int(costs[level])


static func effect_for_level(facility_id: String, level: int) -> String:
	match facility_id:
		"training_yard":
			return "+%d training gain, -%d%% injury risk" % [level, level * 8]
		"infirmary":
			return "+%d extra recovery day(s) on Rest" % level
		"scout_hall":
			return "+%d day(s) to scout reports" % level
		"market":
			return "-%d%% sign fees, +%d%% sell prices" % [level * 5, level * 8]
	return "No effect."
