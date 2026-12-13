class_name LanistaTactics
extends RefCounted

## Five tactical plans. Each entry is read by the combat engine and match UI.

const ORDER := ["balanced", "all_out", "iron_guard", "dirty_tricks", "flank_blitz"]

const PLANS := {
	"balanced": {
		"name": "Balanced",
		"summary": "No bonuses. No penalties.",
		"tradeoff": "A steady default when you do not want to expose a weakness.",
		"hit": 0.0,
		"damage": 0.0,
		"crit": 0.0,
		"incoming": 0.0,
		"guard": 0.0,
		"bleed": 0.0,
		"flank": false,
	},
	"all_out": {
		"name": "All-Out Offense",
		"summary": "+12% damage, +5% crit, +4% hit.",
		"tradeoff": "Trade-off: take 12% more damage; guard discipline suffers.",
		"hit": 0.04,
		"damage": 0.12,
		"crit": 0.05,
		"incoming": 0.12,
		"guard": -0.08,
		"bleed": 0.0,
		"flank": false,
	},
	"iron_guard": {
		"name": "Iron Guard",
		"summary": "-12% incoming damage and stronger guard holds.",
		"tradeoff": "Trade-off: -10% damage and -3% hit. Grind, do not gamble.",
		"hit": -0.03,
		"damage": -0.10,
		"crit": 0.0,
		"incoming": -0.12,
		"guard": 0.14,
		"bleed": 0.0,
		"flank": false,
	},
	"dirty_tricks": {
		"name": "Dirty Tricks",
		"summary": "+7% crit and a chance to open bleeding wounds.",
		"tradeoff": "Trade-off: -4% hit and no defensive bonus.",
		"hit": -0.04,
		"damage": 0.0,
		"crit": 0.07,
		"incoming": 0.0,
		"guard": 0.0,
		"bleed": 0.26,
		"flank": false,
	},
	"flank_blitz": {
		"name": "Flank & Blitz",
		"summary": "+7% hit, +5% damage, and back-rank targeting.",
		"tradeoff": "Trade-off: take 6% more damage and lose some staying power.",
		"hit": 0.07,
		"damage": 0.05,
		"crit": 0.0,
		"incoming": 0.06,
		"guard": -0.03,
		"bleed": 0.0,
		"flank": true,
	},
}


static func get_plan(plan_id: String) -> Dictionary:
	return PLANS.get(plan_id, PLANS["balanced"])


static func plan_name(plan_id: String) -> String:
	return str(get_plan(plan_id).get("name", "Balanced"))


static func is_valid(plan_id: String) -> bool:
	return PLANS.has(plan_id)
