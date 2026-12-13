class_name LanistaHouses
extends RefCounted

## Persistent rival ludus houses for the arena circuit.

const HOUSES := [
	{
		"id": "crimson_pack",
		"name": "The Crimson Pack",
		"home": "The Bloodworks",
		"color": "#b24a3d",
		"motto": "Blood remembers.",
		"strength": 0.92,
	},
	{
		"id": "iron_legion",
		"name": "Iron Legion",
		"home": "The Old Barracks",
		"color": "#8fb3c4",
		"motto": "Discipline is a blade.",
		"strength": 0.99,
	},
	{
		"id": "dune_jackals",
		"name": "Dune Jackals",
		"home": "The Sunken Oasis",
		"color": "#d6b36b",
		"motto": "We hunt at noon.",
		"strength": 0.95,
	},
	{
		"id": "frostborn",
		"name": "Frostborn",
		"home": "The Northern Gate",
		"color": "#9bb6c8",
		"motto": "Winter does not yield.",
		"strength": 1.02,
	},
	{
		"id": "sun_serpents",
		"name": "Sun Serpents",
		"home": "The Gilded Court",
		"color": "#cf7a5e",
		"motto": "Strike where light blinds.",
		"strength": 1.04,
	},
	{
		"id": "broken_crown",
		"name": "The Broken Crown",
		"home": "The Ruined Forum",
		"color": "#a58b53",
		"motto": "Every king falls.",
		"strength": 1.08,
	},
	{
		"id": "ashen_bulls",
		"name": "Ashen Bulls",
		"home": "The Smoke Pits",
		"color": "#b97855",
		"motto": "Breathe ash. Keep walking.",
		"strength": 1.0,
	},
	{
		"id": "night_talons",
		"name": "Night Talons",
		"home": "The Black Balcony",
		"color": "#9cba7d",
		"motto": "The dark keeps score.",
		"strength": 1.05,
	},
]


static func get_house(house_id: String) -> Dictionary:
	for house in HOUSES:
		if str(house.get("id", "")) == house_id:
			return house
	return {}


static func get_house_by_index(index: int) -> Dictionary:
	if HOUSES.is_empty():
		return {}
	return HOUSES[posmod(index, HOUSES.size())]


static func house_color(house_id: String) -> Color:
	var house := get_house(house_id)
	return Color(str(house.get("color", "#d3b16b")))
