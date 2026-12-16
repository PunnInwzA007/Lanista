extends RefCounted
## Read the canonical baseline once per process without changing user state.

const PATH := "res://data/initial/initial_database.json"
const FORMAT_VERSION := 1

static var _document := _read_document()


static func section(field: String) -> Variant:
	return _document.get(field)


static func _read_document() -> Dictionary:
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		return {}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK or not parser.data is Dictionary:
		return {}
	if parser.data.get("version") != FORMAT_VERSION:
		return {}
	return parser.data


static func strings(value: Variant) -> bool:
	if not value is Array or value.is_empty():
		return false
	for item in value:
		if not item is String or item.is_empty():
			return false
	return true


static func integer_in_range(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and value >= minimum and value <= maximum and value == floor(value)
