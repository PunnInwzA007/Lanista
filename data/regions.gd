class_name Regions
extends RefCounted

## Locked regional catalogs for Phase 1. Every recruit is assembled from the
## selected region's arrays; there is no cross-region appearance blending.

const REGION_ORDER := [
	"rome",
	"britain",
	"siam",
	"africa",
	"germania",
	"middle_east",
]

const SKIN_TONES := {
	"fair": {"label": "Fair", "color": "#f1d4bb"},
	"pale": {"label": "Pale", "color": "#e8c9ad"},
	"ruddy": {"label": "Ruddy", "color": "#d9a07f"},
	"olive": {"label": "Olive", "color": "#c99b70"},
	"tan": {"label": "Tan", "color": "#b97f51"},
	"golden_tan": {"label": "Golden Tan", "color": "#a9713f"},
	"brown": {"label": "Brown", "color": "#8a5a35"},
	"dark": {"label": "Dark", "color": "#5f3b25"},
	"deep_dark": {"label": "Deep Dark", "color": "#3c2618"},
}

const HAIR_COLORS := {
	"black": {"label": "Black", "color": "#15110f"},
	"dark_brown": {"label": "Dark Brown", "color": "#2f2018"},
	"brown": {"label": "Brown", "color": "#5a3a24"},
	"auburn": {"label": "Auburn", "color": "#7b3b25"},
	"red": {"label": "Red", "color": "#a64b32"},
	"blonde": {"label": "Blonde", "color": "#d9b86c"},
	"yellow": {"label": "Yellow", "color": "#e8cf7a"},
}

const HAIR_STYLES := {
	"short": {"label": "Short"},
	"cropped": {"label": "Cropped"},
	"wavy": {"label": "Wavy"},
	"braided": {"label": "Braided"},
	"long": {"label": "Long"},
	"curly": {"label": "Curly"},
	"thick": {"label": "Thick"},
	"unkempt": {"label": "Unkempt"},
}

const APPEARANCE := {
	"skin": SKIN_TONES,
	"hair_color": HAIR_COLORS,
	"hair_style": HAIR_STYLES,
}

const InitialDatabase := preload("res://data/initial_database.gd")
static var REGIONS := _load_baseline()


static func _load_baseline() -> Dictionary:
	var source: Variant = InitialDatabase.section("regions")
	if not source is Dictionary:
		return {}
	var rows: Dictionary = source.duplicate(true)
	if not rows is Dictionary or rows.size() != REGION_ORDER.size():
		return {}
	for region_id in REGION_ORDER:
		var region: Variant = rows.get(region_id)
		if not region is Dictionary or not region.get("recruit_pool") is Dictionary:
			return {}
		# Keep the gameplay-facing region shape for scouting and existing UI.
		region.merge(region["recruit_pool"], true)
		region.erase("recruit_pool")
		for key in ["name", "blurb"]:
			if not region.get(key) is String or region[key].is_empty():
				return {}
		for key in ["name_pool", "favored_traits", "favored_roles", "skin", "hair_color", "hair_style", "surnames"]:
			if not InitialDatabase.strings(region.get(key)):
				return {}
		for role in region["favored_roles"]:
			if role not in TacticalRoles.CLASS_DEFAULTS:
				return {}
		for category in APPEARANCE:
			for id in region[category]:
				if not APPEARANCE[category].has(id):
					return {}
		var personal: Variant = region.get("personal")
		if not personal is Dictionary:
			return {}
		for key in ["origins", "backgrounds", "temperaments", "quirks", "notes"]:
			if not InitialDatabase.strings(personal.get(key)):
				return {}
		var ages: Variant = personal.get("ages")
		if not ages is Array or ages.size() != 2:
			return {}
		if not InitialDatabase.integer_in_range(ages[0], 16, 80) or not InitialDatabase.integer_in_range(ages[1], ages[0], 80):
			return {}
		if region.has("perk"):
			if not region["perk"] is Dictionary or not region["perk"].get("name") is String or not region["perk"].get("text") is String:
				return {}
	return rows


static func get_region(region_id: String) -> Dictionary:
	var data: Dictionary = REGIONS.get(region_id, {})
	return data


static func region_name(region_id: String) -> String:
	var data := get_region(region_id)
	return str(data.get("name", region_id.capitalize()))


static func get_personal(region_id: String) -> Dictionary:
	var data: Dictionary = get_region(region_id).get("personal", {})
	return data


static func get_surnames(region_id: String) -> Array:
	var data: Array = get_region(region_id).get("surnames", [])
	return data


static func region_perk(region_id: String) -> Dictionary:
	var data := get_region(region_id)
	var perk: Dictionary = data.get("perk", {})
	return perk


static func appearance_entry(category: String, key: String) -> Dictionary:
	var bank: Dictionary = APPEARANCE.get(category, {})
	var entry: Dictionary = bank.get(key, {})
	return entry


static func appearance_label(category: String, key: String) -> String:
	var entry := appearance_entry(category, key)
	return str(entry.get("label", key.capitalize()))


static func appearance_color(category: String, key: String) -> Color:
	var entry := appearance_entry(category, key)
	return Color(str(entry.get("color", "#887a68")))
