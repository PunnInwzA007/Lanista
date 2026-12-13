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

const SURNAMES := {
	"rome": ["Aurelius", "Valerius", "Corvus", "Nerva", "Flaccus", "Sabinus", "Rufus", "Maximus"],
	"britain": ["Mistrunner", "Oakenshield", "Ravenmark", "Hillborn", "Fenwalker", "Dumnorix", "Cunovax", "Ashford"],
	"siam": ["Srisuk", "Chaiya", "Rattanakorn", "Khamdee", "Sombat", "Prasert", "Saengthong", "Niran"],
	"africa": ["Merotic", "Napatan", "Aksumite", "Riverborn", "Sunshield", "Kandake", "Dunewalker", "Meroe"],
	"germania": ["Wolfsbane", "Ironhand", "Stormcrow", "Ashbeard", "Ravenson", "Frostborn", "Shieldbreaker", "Battleworn"],
	"middle_east": ["al-Rashid", "al-Farid", "of Merv", "of Ctesiphon", "Khashayar", "Suren", "Bahram", "Zand", "Faktim"],
}

const APPEARANCE := {
	"skin": SKIN_TONES,
	"hair_color": HAIR_COLORS,
	"hair_style": HAIR_STYLES,
}

const PERSONAL_INFO := {
	"rome": {
		"ages": [18, 34],
		"origins": ["The Subura", "Ostia docks", "Campania vineyard", "The Aventine"],
		"backgrounds": ["Former legionnaire", "Runaway slave", "Butcher's apprentice", "Debt-bound brawler"],
		"temperaments": ["Stoic", "Proud", "Methodical", "Hot-blooded"],
		"quirks": ["Drills before dawn", "Counts under his breath", "Shares bread with the newest recruit"],
		"notes": ["Wants to buy a family name.", "Keeps a cracked legion token.", "Distrusts easy victories."],
	},
	"britain": {
		"ages": [17, 31],
		"origins": ["The misted fenlands", "A hillfort on the chalk", "The northern moors", "A river settlement"],
		"backgrounds": ["Tribal champion", "Hound keeper", "Charcoal burner", "Oath-sworn shieldbearer"],
		"temperaments": ["Stubborn", "Watchful", "Wry", "Storm-hearted"],
		"quirks": ["Paints blue lines before battle", "Sings old songs when nervous", "Refuses to show pain"],
		"notes": ["Homesick for the rain.", "Swore an oath to a fallen chief.", "Trusts actions, not words."],
	},
	"siam": {
		"ages": [16, 29],
		"origins": ["The Ayutthaya canals", "A river market", "The golden plains", "A mountain village"],
		"backgrounds": ["Temple fighter", "Boat guard", "Rice farmer", "Traveling performer"],
		"temperaments": ["Patient", "Precise", "Quietly proud", "Playful"],
		"quirks": ["Wraps hands with bright cloth", "Feints left before every bout", "Never wastes a step"],
		"notes": ["Sends coin home when possible.", "Studies every opponent's feet.", "Believes patience wins wars."],
	},
	"africa": {
		"ages": [18, 35],
		"origins": ["The Nubian reach", "An Aksumite caravan", "The southern grasslands", "A river kingdom"],
		"backgrounds": ["Palace guard", "Elephant handler", "Salt trader", "Village champion"],
		"temperaments": ["Enduring", "Fearless", "Warm", "Unshaken"],
		"quirks": ["Braids a bead into each victory", "Never takes the first step back", "Laughs at the crowd"],
		"notes": ["Carries a carved family token.", "Fights for a younger sibling.", "Values the camp's shared meals."],
	},
	"germania": {
		"ages": [17, 33],
		"origins": ["The black forest", "A Rhine marsh", "A hilltop hall", "The frozen north road"],
		"backgrounds": ["War-band raider", "Hunter", "Smith's apprentice", "Fen scout"],
		"temperaments": ["Ferocious", "Defiant", "Blunt", "Restless"],
		"quirks": ["Marks each scar with ash", "Howls before the gate opens", "Tests every blade's balance"],
		"notes": ["Has no interest in subtle politics.", "Trades tales for strong drink.", "Respects only courage."],
	},
	"middle_east": {
		"ages": [18, 36],
		"origins": ["A caravan road", "The old Persian quarter", "A desert oasis", "A hill city"],
		"backgrounds": ["Caravan guard", "Street duelist", "Disgraced officer", "Temple attendant"],
		"temperaments": ["Cunning", "Swift", "Watchful", "Dry-humored"],
		"quirks": ["Quotes old proverbs before a strike", "Keeps a set of loaded dice", "Reads the crowd like a map"],
		"notes": ["Knows the value of every coin.", "Collects other fighters' tells.", "Plans three moves ahead."],
	},
}

const REGIONS := {
	"rome": {
		"name": "Rome",
		"blurb": "Disciplined fighters from the heart of the Republic.",
		"name_pool": [
			"Marcus", "Lucius", "Gaius", "Titus", "Quintus", "Decimus",
			"Flavius", "Cassius", "Aurelian", "Drusus", "Varro", "Severus",
		],
		"skin": ["fair", "olive", "tan"],
		"hair_color": ["black", "dark_brown", "brown", "auburn"],
		"hair_style": ["short", "cropped", "wavy"],
		"favored_traits": ["Disciplined", "Stoic", "Proud"],
		"favored_roles": ["Iron Wall", "Viper"],
		"perk": {
			"name": "Disciplined Formation",
			"text": "With at least 2 Romans standing: +5% hit, -5% incoming damage, and more reliable guard holds. Roman training injury risk is reduced by 30%.",
		},
	},
	"britain": {
		"name": "Britain",
		"blurb": "Fair-skinned warriors of the misted northern isles.",
		"name_pool": [
			"Caratacus", "Cunobelinus", "Togodumnus", "Segovax", "Mandubrax",
			"Cogidubnus", "Arvirargus", "Adminius", "Vosenius", "Dubnovellus",
			"Brennus", "Catuvolcus",
		],
		"skin": ["fair", "pale"],
		"hair_color": ["blonde", "yellow", "brown", "black"],
		"hair_style": ["short", "long", "braided"],
		"favored_traits": ["Resilient", "Stubborn", "Brave"],
		"favored_roles": ["Iron Wall", "Harrier"],
	},
	"siam": {
		"name": "Siam",
		"blurb": "Precise, quick-handed fighters from the golden south.",
		"name_pool": [
			"Nok", "Kham", "Saeng", "Prasit", "Chai", "Anan",
			"Somchai", "Kiet", "Rong", "Suriya", "Decha", "Niran", "Panyawat",
		],
		"skin": ["tan", "golden_tan"],
		"hair_color": ["black"],
		"hair_style": ["short"],
		"favored_traits": ["Agile", "Patient", "Precise"],
		"favored_roles": ["Viper", "Harrier"],
	},
	"africa": {
		"name": "Africa",
		"blurb": "Powerful fighters drawn from the southern kingdoms.",
		"name_pool": [
			"Taharqa", "Kashta", "Piye", "Shabaka", "Natakamani", "Amanitore",
			"Ezana", "Kaleb", "Armah", "Yodit", "Senkamanisken", "Nastasen",
		],
		"skin": ["dark", "deep_dark"],
		"hair_color": ["black", "dark_brown"],
		"hair_style": ["curly", "thick"],
		"favored_traits": ["Powerful", "Enduring", "Fearless"],
		"favored_roles": ["Reaper", "Iron Wall"],
	},
	"germania": {
		"name": "Germania",
		"blurb": "Hardy forest warriors from beyond the Rhine.",
		"name_pool": [
			"Arminius", "Segimer", "Segestes", "Inguiomer", "Maroboduus",
			"Vannius", "Catualda", "Italicus", "Wulfric", "Hariulf",
			"Baldric", "Theodric",
		],
		"skin": ["fair", "ruddy"],
		"hair_color": ["blonde", "red", "brown", "black"],
		"hair_style": ["long", "braided", "unkempt"],
		"favored_traits": ["Ferocious", "Hardy", "Defiant"],
		"favored_roles": ["Reaper", "Iron Wall"],
	},
	"middle_east": {
		"name": "Middle East",
		"blurb": "Cunning duelists from the caravan roads and old empires.",
		"name_pool": [
			"Darius", "Cyrus", "Artaxerxes", "Xerxes", "Orodes", "Mithridates",
			"Tigranes", "Vologases", "Ardashir", "Shapur", "Narseh", "Yazdegerd",
		],
		"skin": ["olive", "tan", "brown"],
		"hair_color": ["black", "dark_brown"],
		"hair_style": ["short", "wavy", "curly"],
		"favored_traits": ["Cunning", "Swift", "Watchful"],
		"favored_roles": ["Viper", "Harrier"],
	},
}

static func get_region(region_id: String) -> Dictionary:
	var data: Dictionary = REGIONS.get(region_id, {})
	return data


static func region_name(region_id: String) -> String:
	var data := get_region(region_id)
	return str(data.get("name", region_id.capitalize()))


static func get_personal(region_id: String) -> Dictionary:
	var data: Dictionary = PERSONAL_INFO.get(region_id, {})
	return data


static func get_surnames(region_id: String) -> Array:
	var data: Array = SURNAMES.get(region_id, [])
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
