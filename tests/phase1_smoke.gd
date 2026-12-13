extends SceneTree

## Phase 1 smoke check: every region's locked appearance and trait bias, plus
## the region-to-scout-to-recruit UI path. Run headless with:
## godot --headless --path . --script res://tests/phase1_smoke.gd

const RegionsData := preload("res://data/regions.gd")
const ScoutManagerScript := preload("res://scripts/scout_manager.gd")
const GladiatorScript := preload("res://scripts/gladiator.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_validate_region_catalogs()
	await _validate_ui()
	if _failures.is_empty():
		print("PHASE1 CHECK: PASS")
		quit(0)
	else:
		for failure in _failures:
			printerr("PHASE1 CHECK: FAIL - " + failure)
		quit(1)


func _validate_region_catalogs() -> void:
	for region_id in RegionsData.REGION_ORDER:
		var data := RegionsData.get_region(region_id)
		_expect(not data.is_empty(), "region data exists: " + region_id)
		for key in ["name_pool", "skin", "hair_color", "hair_style", "favored_traits", "favored_roles"]:
			_expect(data.has(key) and not data[key].is_empty(), "%s has %s" % [region_id, key])

		var manager = ScoutManagerScript.new(4242)
		_expect(manager.select_region(region_id), "select region " + region_id)
		var batch: Array = manager.scout(6)
		_expect(batch.size() == 6, "%s scouts six recruits" % region_id)
		var seen_names: Array[String] = []
		var seen_ids: Array[String] = []
		var favored_traits: Array = data.get("favored_traits", [])
		for gladiator in batch:
			_expect(gladiator.region == region_id, "region lock: " + region_id)
			_expect(gladiator.age >= 16 and gladiator.age <= 40, "age generated")
			_expect(not gladiator.first_name.is_empty() and not gladiator.last_name.is_empty(), "full name parts generated")
			_expect(gladiator.name == gladiator.full_name, "display name is full name")
			_expect(gladiator.star_rating() >= 0.5 and gladiator.star_rating() <= 5.0, "gladiator star rating range")
			for info_key in ["origin", "background", "temperament", "quirk", "note"]:
				_expect(not str(gladiator.personal_info.get(info_key, "")).is_empty(), "personal info " + info_key)
			_expect(gladiator.first_name in data["name_pool"], "given name from %s pool: %s" % [region_id, gladiator.first_name])
			_expect(not seen_names.has(gladiator.name), "unique name in batch: " + gladiator.name)
			seen_names.append(gladiator.name)
			_expect(not seen_ids.has(gladiator.id), "unique id: " + gladiator.id)
			seen_ids.append(gladiator.id)
			_expect(gladiator.appearance["skin"] in data["skin"], "locked skin: " + str(gladiator.appearance["skin"]))
			_expect(gladiator.appearance["hair_color"] in data["hair_color"], "locked hair color: " + str(gladiator.appearance["hair_color"]))
			_expect(gladiator.appearance["hair_style"] in data["hair_style"], "locked hair style: " + str(gladiator.appearance["hair_style"]))
			_expect(gladiator.role in GladiatorScript.ROLES, "valid role: " + gladiator.role)
			_expect(gladiator.traits.size() >= 2 and gladiator.traits.size() <= 3, "trait count")
			var favored_count := 0
			for trait_name in gladiator.traits:
				if trait_name in favored_traits:
					favored_count += 1
			_expect(favored_count >= 1, "trait bias for " + region_id)
			for stat_id in GladiatorScript.STAT_KEYS:
				var value := int(gladiator.stats.get(stat_id, -1))
				_expect(value >= 20 and value <= 92, "stat range %s=%d" % [stat_id, value])

		var first = batch[0]
		_expect(manager.recruit(first), "recruit succeeds")
		_expect(manager.roster.has(first), "roster contains recruit")
		_expect(not manager.recruits.has(first), "recruit leaves pool")
		_expect(first.history.size() >= 2, "recruit history recorded")
		_expect(not manager.recruit(first), "duplicate recruit rejected")
	print("Region catalog checks complete.")


func _validate_ui() -> void:
	var scene = load("res://scenes/scout_test.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	var manager = scene.get("_manager")
	_expect(manager != null, "UI manager exists")
	_expect(manager.selected_region == "rome", "UI starts on Rome")
	_expect(manager.roster.is_empty(), "UI camp starts empty")
	_expect(manager.recruits.is_empty(), "UI recruit pool starts empty")
	await _capture("empty_rome")

	var britain := _find_button("Britain")
	_expect(britain != null, "Britain button exists")
	if britain != null:
		britain.pressed.emit()
		await process_frame
	_expect(manager.selected_region == "britain", "Britain button selects region")
	_expect(manager.recruits.is_empty(), "region change clears stale pool")
	var hint_label: Label = scene.get("_region_hint")
	_expect(hint_label != null and "misted northern isles" in hint_label.text, "region hint updates")

	var scout_button := _find_button_prefix("Scout Britain")
	_expect(scout_button != null, "scout button labels selected region")
	if scout_button != null:
		scout_button.pressed.emit()
		await process_frame
	_expect(manager.recruits.size() == ScoutManagerScript.DEFAULT_RECRUIT_COUNT, "scout button fills pool")
	_expect(manager.recruits.all(func(item): return item.region == "britain"), "UI recruits stay region-locked")
	await _capture("scouted")

	var recruit_buttons := _find_buttons("Recruit")
	_expect(recruit_buttons.size() == manager.recruits.size(), "one recruit button per card")
	if not recruit_buttons.is_empty():
		recruit_buttons[0].pressed.emit()
		await process_frame
	_expect(manager.roster.size() == 1, "recruit button adds to camp")
	_expect(manager.recruits.size() == ScoutManagerScript.DEFAULT_RECRUIT_COUNT - 1, "recruit button removes card from pool")
	await _capture("recruited")

	scene.queue_free()
	await process_frame


func _capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	var texture := root.get_texture()
	if texture == null:
		return
	var image := texture.get_image()
	if image == null:
		return
	var path := ProjectSettings.globalize_path("res://.godot/ui_%s.png" % label)
	var result := image.save_png(path)
	_expect(result == OK, "screenshot saved: " + label)


func _find_button(text: String) -> Button:
	for node in root.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and button.text == text:
			return button
	return null


func _find_button_prefix(prefix: String) -> Button:
	for node in root.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and button.text.begins_with(prefix):
			return button
	return null


func _find_buttons(text: String) -> Array[Button]:
	var found: Array[Button] = []
	for node in root.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and button.text == text:
			found.append(button)
	return found


func _expect(condition: bool, what: String) -> void:
	if not condition:
		_failures.append(what)
