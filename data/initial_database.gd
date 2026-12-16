extends RefCounted
## Read the versioned baseline documents without creating or changing user state.

const DIRECTORY := "res://data/initial"
const FORMAT_VERSION := 1


static func read(path: String, field: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK or not parser.data is Dictionary:
		return null
	if parser.data.get("version") != FORMAT_VERSION:
		return null
	return parser.data.get(field)


static func strings(value: Variant) -> bool:
	if not value is Array or value.is_empty():
		return false
	for item in value:
		if not item is String or item.is_empty():
			return false
	return true


static func integer_in_range(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and value >= minimum and value <= maximum and value == floor(value)
