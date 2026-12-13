class_name ArenaConditions
extends RefCounted

## Per-bout arena conditions, consumed by CombatEngine and the match UI.

const CONDITIONS := [
	{
		"id": "packed_sand",
		"name": "Packed Sand",
		"description": "A close, honest crowd. No arena modifiers.",
		"hit": 0.0,
		"damage": 1.0,
		"crit": 0.0,
		"guard": 0.0,
		"intensity": 1.0,
	},
	{
		"id": "blood_slick",
		"name": "Blood-Slick Sand",
		"description": "Old blood makes every exchange frantic: +4% crit, -2% hit, intensity rises faster.",
		"hit": -0.02,
		"damage": 1.0,
		"crit": 0.04,
		"guard": 0.0,
		"intensity": 1.16,
	},
	{
		"id": "blazing_sun",
		"name": "Blazing Sun",
		"description": "Heat and glare: +8% damage, -3% hit, but the crowd tires and intensity grows slowly.",
		"hit": -0.03,
		"damage": 1.08,
		"crit": 0.0,
		"guard": 0.0,
		"intensity": 0.88,
	},
	{
		"id": "tight_palisade",
		"name": "Tight Palisade",
		"description": "Walls crowd the sand: -2% hit, +5% guard holds, -5% damage, intensity rises a little faster.",
		"hit": -0.02,
		"damage": 0.95,
		"crit": 0.0,
		"guard": 0.05,
		"intensity": 1.05,
	},
	{
		"id": "howling_mob",
		"name": "Howling Mob",
		"description": "A vicious crowd: +2% hit, +3% damage, and intensity builds much faster.",
		"hit": 0.02,
		"damage": 1.03,
		"crit": 0.0,
		"guard": 0.0,
		"intensity": 1.32,
	},
]


static func random_condition(rng: RandomNumberGenerator) -> Dictionary:
	return CONDITIONS[rng.randi_range(0, CONDITIONS.size() - 1)].duplicate(true)


static func get_condition(condition_id: String) -> Dictionary:
	for condition in CONDITIONS:
		if str(condition.get("id", "")) == condition_id:
			return condition.duplicate(true)
	return CONDITIONS[0].duplicate(true)
