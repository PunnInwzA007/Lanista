extends Window
## Read-only reference to the regional catalog and this campaign's rival baseline.

const UI := preload("res://scripts/ui_kit.gd")
const RegionsData := preload("res://data/regions.gd")
const HousesData := preload("res://scripts/rival_houses.gd")

var _houses: Array
var _fallen: Array
var _picker: OptionButton
var _details: RichTextLabel


func _init(houses: Array, fallen: Array = []) -> void:
	_houses = houses
	_fallen = fallen
	name = "FactionDirectory"
	title = "Factions & Regions"
	exclusive = true
	transient = true
	unresizable = true
	visible = false
	min_size = Vector2i(420, 300)


func _ready() -> void:
	close_requested.connect(queue_free)
	var panel := UI.panel(UI.PANEL, UI.BORDER, 0)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var padding := UI.padding(18, 14)
	panel.add_child(padding)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	padding.add_child(column)
	_picker = OptionButton.new()
	_picker.name = "FactionPicker"
	_picker.fit_to_longest_item = false
	UI.style_header_action(_picker)
	column.add_child(_picker)
	_details = RichTextLabel.new()
	_details.name = "FactionDetails"
	_details.selection_enabled = true
	_details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_details.add_theme_font_size_override("normal_font_size", 13)
	_details.add_theme_color_override("default_color", UI.TEXT)
	column.add_child(_details)
	var close := Button.new()
	close.text = "CLOSE"
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	UI.style_header_action(close)
	close.pressed.connect(queue_free)
	column.add_child(close)

	_picker.add_separator("REGIONS")
	for region_id in RegionsData.REGION_ORDER:
		_add_entry(RegionsData.region_name(region_id), "region", region_id)
	_picker.add_separator("RIVAL HOUSES")
	for house in _houses:
		_add_entry(house["name"], "house", house["id"])
	_picker.item_selected.connect(_select_entry)
	_picker.select(1)
	_select_entry(1)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _add_entry(label: String, category: String, id: String) -> void:
	_picker.add_item(label)
	_picker.set_item_metadata(_picker.item_count - 1, {"category": category, "id": id})


func _select_entry(index: int) -> void:
	var entry: Dictionary = _picker.get_item_metadata(index)
	if entry["category"] == "region":
		_show_region(entry["id"])
	else:
		_show_house(HousesData.get_house(entry["id"], _houses))


func _show_region(region_id: String) -> void:
	var region := RegionsData.get_region(region_id)
	var associated := PackedStringArray()
	for house in _houses:
		if house["region"] == region_id:
			associated.append(house["name"])
	var lines := PackedStringArray([
		region["name"], region["blurb"], "",
		"Favored backgrounds   " + " · ".join(region["favored_roles"]),
		"Common traits   " + " · ".join(region["favored_traits"]),
		"Home of   " + (", ".join(associated) if not associated.is_empty() else "No circuit house"),
	])
	var perk := RegionsData.region_perk(region_id)
	if not perk.is_empty():
		lines.append_array(["", perk["name"], perk["text"]])
	_details.text = "\n".join(lines)


func _show_house(house: Dictionary) -> void:
	var lines := PackedStringArray([
		house["name"], "%s · %s" % [house["home"], RegionsData.region_name(house["region"])],
		"“%s”" % house["motto"], "", house["identity"], house["tendencies"], "", "Current squad",
	])
	var roster: Array = house["roster"]
	for index in roster.size():
		var fighter: Dictionary = roster[index]
		var assignment: String = fighter["tactical_role"] if index < HousesData.STARTER_COUNT else "Reserve"
		lines.append("%s %s  ·  %s  ·  %s" % [
			fighter["first_name"], fighter["last_name"], fighter["role"], assignment,
		])
	for entry in _fallen:
		if entry["house_id"] == house["id"]:
			lines.append("%s  ·  Deceased on day %d" % [entry["name"], entry["day"]])
	_details.text = "\n".join(lines)
