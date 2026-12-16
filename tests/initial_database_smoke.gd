extends SceneTree

const InitialDatabase := preload("res://data/initial_database.gd")
const Store := preload("res://scripts/campaign_saves.gd")
const Snapshot := preload("res://scripts/campaign_snapshot.gd")
const RegionsData := preload("res://data/regions.gd")
const HousesData := preload("res://scripts/rival_houses.gd")

var _failures := 0
var _directory := "user://initial-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var state = root.get_node("GameState")
	_expect(state.start_new_campaign("WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW", "standard", "rookies", 1234), "found a campaign")
	var first: CampManager = state.camp
	_expect(state.start_new_campaign("Second House", "standard", "rookies", 8765), "found a second campaign")
	var second: CampManager = state.camp
	var baseline := HousesData.new_campaign_houses()
	for house in baseline:
		_expect(house["roster"].size() >= 8, "every initial house fields at least eight fighters")
	var installed := DirAccess.get_files_at("res://data/initial")
	_expect(installed == PackedStringArray(["initial_database.json"]), "only the canonical baseline file is shipped")
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(InitialDatabase.PATH))
	_expect(raw is Dictionary and raw.get("version") == InitialDatabase.FORMAT_VERSION, "canonical envelope version")
	if raw is Dictionary:
		_expect(HousesData.join_baseline(raw) == baseline and raw["regions"].keys() == RegionsData.REGIONS.keys(), "both catalogs come from the canonical file")
		var broken: Dictionary = raw.duplicate(true)
		broken["house_rosters"][0]["gladiator_id"] = "missing_fighter"
		_expect(HousesData.join_baseline(broken).is_empty(), "reject dangling roster foreign keys")
		broken = raw.duplicate(true)
		broken["house_rosters"][1]["tactical_slot"] = broken["house_rosters"][0]["tactical_slot"]
		_expect(HousesData.join_baseline(broken).is_empty(), "reject conflicting lineup positions")
	_expect(baseline.size() == 8 and RegionsData.REGIONS.size() == 6, "eight houses and six regions from disk")
	_expect(JSON.stringify(first.rival_houses) == JSON.stringify(second.rival_houses), "fixed rival baseline across seeds")
	_expect(JSON.stringify(first.rival_houses) == JSON.stringify(baseline), "campaign starts from the file baseline")
	_expect(_fighter_names(first.get_roster()) != _fighter_names(second.get_roster()), "the player roster still varies across seeds")
	_expect(JSON.stringify(Snapshot.encode(first)["transfer_market"]) ==
		JSON.stringify(Snapshot.encode(second)["transfer_market"]), "day-one reserve listings are fixed")

	var seasoned := CampManager.new(1234)
	seasoned.start_campaign("Seasoned", "scavenger", "seasoned")
	var veterans := CampManager.new(1234)
	veterans.start_campaign("Veterans", "patron", "veterans")
	_expect(first.gold == 500 and seasoned.gold == 250 and veterans.gold == 900, "treasury presets")
	for index in first.get_roster().size():
		_expect(first.get_roster()[index].stat_total() < seasoned.get_roster()[index].stat_total()
			and seasoned.get_roster()[index].stat_total() < veterans.get_roster()[index].stat_total(), "ordered squad tier stats")

	if not baseline.is_empty():
		baseline[0]["roster"][0]["role_affinity"]["Breaker"] = 7
		_expect(not HousesData.valid_houses(baseline), "reject invalid baseline affinity")
		_check_rival_bout(first, second)
	_check_scouting(seasoned, second)
	_check_save_compatibility(state, first)
	_check_reserve_transfer(state)
	await _check_rival_losses(state)

	var screen := load("res://scenes/camp_screen.tscn").instantiate() as Control
	state.camp = first
	root.add_child(screen)
	current_scene = screen
	await process_frame
	await process_frame
	await _check_directory(screen, first)
	await _check_save_ui(screen, state)
	for resolution in [Vector2i(1024, 600), Vector2i(1920, 1080)]:
		await _check_header_layout(resolution)

	for filename in DirAccess.get_files_at(_directory):
		DirAccess.remove_absolute(_directory.path_join(filename))
	DirAccess.remove_absolute(_directory)
	print("INITIAL CHECK: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(int(_failures > 0))


func _check_rival_bout(first: CampManager, second: CampManager) -> void:
	var event := first.event_on_day(1)
	var second_event := second.event_on_day(1)
	_expect(event["house_id"] == second_event["house_id"], "deterministic opening opponent")
	_expect(first.accept_calendar_event(event["id"])["ok"], "prepare first opening rival bout")
	_expect(second.accept_calendar_event(second_event["id"])["ok"], "prepare second opening rival bout")
	var opponents: Array = first.pending_match.get("enemy", [])
	var second_opponents: Array = second.pending_match.get("enemy", [])
	_expect(opponents.size() == 4 and second_opponents.size() == 4, "both bouts have four opponents")
	if opponents.size() != 4 or second_opponents.size() != 4:
		return
	var house: Dictionary = first.get_rival_house(event["house_id"])
	var rows: Array = house["roster"]
	for index in opponents.size():
		var fighter: Gladiator = opponents[index]
		var row: Dictionary = rows[index]
		_expect(fighter.name == "%s %s" % [row["first_name"], row["last_name"]], "bout fighters belong to the scheduled rival")
		_expect(fighter.tactical_role == row["tactical_role"] and fighter.tactical_slot == row["tactical_slot"], "fixed row-locked formation")
		for role in TacticalRoles.ROLES:
			_expect(fighter.role_affinity_for(role) == int(row["role_affinity"][role]), "fixed role affinity")
		_expect(fighter.stats == second_opponents[index].stats and fighter.id == second_opponents[index].id, "deterministic fighter construction")
	var base_strength: int = int(rows[0]["stats"]["str"])
	opponents[0].stats["str"] = 99
	_expect(int(rows[0]["stats"]["str"]) == base_strength and second_opponents[0].get_stat("str") != 99, "bout resources cannot change the baseline")
	opponents[0].stats["str"] = second_opponents[0].get_stat("str")

	var second_players: Array[Dictionary] = []
	for id in second.lineup:
		second_players.append({"id": id, "alive": true, "hp": 50, "max_hp": 50})
	var launch := second.launch_pending_match()
	second.resolve_match(launch["bout"]["bout_id"], {"player_won": true, "player": second_players})
	_expect(second.pending_match.get("round") == 2 and second.pending_match.get("house_id") == second_event["house_id"]
		and second.pending_match.get("arena") == second_event["arena"], "later scheduled rounds retain the opponent and arena")


func _check_scouting(first: CampManager, second: CampManager) -> void:
	# Set up the full five-level progression with funds for paid runs.
	first.gold = 5000
	second.gold = 5000
	var next_id: int = first.scout._next_id
	var runs_differ := false
	for level in range(1, 6):
		_expect(first.upgrade_scout()["ok"] and second.upgrade_scout()["ok"], "buy scout network level %d" % level)
		if level == 1:
			_expect(first.upgrade_facility("scout_hall")["ok"], "upgrade Scout Hall")
		var gold_before := first.gold
		var expected_cost := maxi(1, roundi(first.SCOUT_RUN_COSTS[level] * 0.95))
		var prospects := first.scout_region("siam")
		var other := second.scout_region("siam")
		var limits: Array = first.SCOUT_BATCH_RANGE[level]
		_expect(first.report_expiry.size() == prospects.size(), "expiry tracks only the active scout report")
		_expect(prospects.size() >= limits[0] and prospects.size() <= limits[1], "level %d scouting batch range" % level)
		_expect(first.gold == gold_before - expected_cost, "level %d pays the Scout Hall discounted cost" % level)
		for fighter in prospects:
			_expect(fighter.star_rating() <= first.SCOUT_STAR_CAPS[level], "level %d scouting star cap" % level)
			_expect(fighter.id == "g%03d" % next_id and fighter.region == "siam", "prospects retain their own IDs and region")
			next_id += 1
		runs_differ = runs_differ or _fighter_names(prospects) != _fighter_names(other)
	_expect(runs_differ, "paid runs vary between campaigns")
	var recruits := _fighter_names(first.get_recruits())
	first.gold = 0
	_expect(first.scout_region("rome").is_empty() and first.selected_region() == "siam"
		and _fighter_names(first.get_recruits()) == recruits, "an unaffordable run preserves the active report")
	_expect(first.advance_day()["upkeep"] == 0, "zero daily upkeep")


func _check_save_compatibility(state: Node, camp: CampManager) -> void:
	var store := Store.new(_directory)
	state.saves = store
	state.camp = camp
	var installed_house_name: String = HousesData.HOUSES[0]["name"]
	camp.rival_houses[0]["name"] = "Campaign-local baseline"
	_expect(HousesData.HOUSES[0]["name"] == installed_house_name, "campaign baseline copy is isolated")
	_expect(state.save_slot("slot-1")["ok"], "write extended campaign save")
	var saved := store.load_slot("slot-1")
	_expect(saved["ok"], "load extended campaign save")
	if not saved["ok"]:
		return
	_expect(saved["camp"].rival_houses[0]["name"] == "Campaign-local baseline", "saved baseline wins over installed data")
	_expect(_fighter_names(saved["camp"].pending_match["enemy"]) == _fighter_names(camp.pending_match["enemy"]), "pending enemy resources survive reload")
	for fighter in saved["camp"].pending_match["player"]:
		_expect(fighter == saved["camp"].find_gladiator(fighter.id), "pending player references relink to roster")
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(_directory.path_join("slot-1.json")))
	if not raw is Dictionary:
		_expect(false, "read legacy fixture envelope")
		return
	var prior := raw.duplicate(true) as Dictionary
	prior["game_version"] = "0.2.2"
	prior["campaign"].erase("rival_baseline")
	prior["campaign"]["rival_houses"] = camp.rival_houses
	var older_file := FileAccess.open(_directory.path_join("prior.json"), FileAccess.WRITE)
	older_file.store_string(JSON.stringify(prior, "\t", false, true))
	older_file.close()
	var older := store.load_slot("prior")
	_expect(older["ok"] and older["camp"].rival_houses[0]["name"] == "Campaign-local baseline",
		"v0.2.2 embedded baselines retain their saved squads")
	raw["game_version"] = "0.2.0"
	raw["campaign"].erase("rival_baseline")
	var file := FileAccess.open(_directory.path_join("legacy.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(raw, "\t", false, true))
	file.close()
	var legacy := store.load_slot("legacy")
	_expect(legacy["ok"], "open pre-database v0.2.0/v1 save")
	if legacy["ok"]:
		_expect(legacy["camp"].rival_houses[0]["name"] == installed_house_name, "legacy saves receive the installed roster baseline")
		_expect(legacy["camp"].calendar == camp.calendar and legacy["camp"].house_records == camp.house_records, "legacy calendar and standings survive")
	camp.rival_houses[0]["name"] = installed_house_name


func _check_reserve_transfer(state: Node) -> void:
	var camp := CampManager.new(4321)
	camp.start_campaign("Transfer Test", "patron", "rookies")
	var store: Store = state.saves
	var listing: Dictionary = camp.transfer_market[0]
	var house_id: String = listing["house_id"]
	var reserve_id: String = listing["reserve_id"]
	var market_id: String = listing["gladiator"].id
	var price: int = listing["price"]
	camp.get_rival_house(house_id)["roster"].resize(5)
	camp.gold = price - 1
	_expect(not camp.buy_market_gladiator(market_id)["ok"] and camp.rival_reserve_index(house_id, reserve_id) >= 0,
		"failed purchase keeps ownership")
	camp.gold = price + 13
	_expect(store.save_slot("before-transfer", camp)["ok"], "save an active reserve listing")
	var loaded := store.load_slot("before-transfer")
	_expect(loaded["ok"], "reload a linked reserve listing")
	if not loaded["ok"]:
		return
	camp = loaded["camp"]
	_expect(camp.buy_market_gladiator(market_id)["ok"] and camp.gold == 13, "transfer charges the listed price once")
	_expect(not camp.buy_market_gladiator(market_id)["ok"] and camp.gold == 13, "repeat purchase cannot charge again")
	for day in 12:
		camp.advance_day()
		_expect(camp.rival_reserve_index(house_id, reserve_id) == -1, "day advancement preserves reserve removal")
	_expect(camp.find_gladiator(market_id) != null, "player owns the fighter")
	_expect(store.save_slot("after-transfer", camp)["ok"], "save a house with no reserves")
	var restored := store.load_slot("after-transfer")
	_expect(restored["ok"], "load a house with no reserves")
	if restored["ok"]:
		var restored_camp: CampManager = restored["camp"]
		_expect(restored_camp.rival_reserve_index(house_id, reserve_id) == -1
			and restored_camp.find_gladiator(market_id) != null, "save preserves sole player ownership")
	var fresh := CampManager.new(4321)
	_expect(fresh.rival_reserve_index(house_id, reserve_id) >= 0, "transfer does not mutate the installed baseline")


func _check_rival_losses(state: Node) -> void:
	var camp := CampManager.new(5678)
	camp.start_campaign("Arena Test", "patron", "rookies")
	var event := camp.event_on_day(1)
	_expect(camp.accept_calendar_event(event["id"])["ok"], "prepare a scheduled rival bout")
	var bout: Dictionary = camp.launch_pending_match()["bout"]
	var house_id: String = bout["house_id"]
	var roster: Array = camp.get_rival_house(house_id)["roster"]
	var original_ids: Array = roster.map(func(row): return row["id"])
	var enemy: Gladiator = bout["enemy"][0]
	var engine := preload("res://scripts/combat_engine.gd").new()
	_expect(engine.setup(bout["player"], bout["enemy"], bout["enemy_name"], bout["arena"]), "assemble combat")
	engine.start()
	engine.enemy_team[0].alive = false
	engine._finish("victory", true)
	camp.resolve_match(bout["bout_id"], engine.result)
	_expect(camp.get_rival_fallen(house_id).size() == 1 and camp.get_rival_fallen(house_id)[0]["id"] == enemy.id,
		"combat casualty is recorded against the original rival ID")
	_expect(roster.size() == original_ids.size() and roster[0]["id"] == original_ids[4],
		"promote the first reserve and restore squad size with a recruit")
	_expect(roster.back()["id"] not in original_ids, "replacement has a new persistent ID")
	var recruit_id: String = roster.back()["id"]
	_expect(camp.pending_match.get("enemy", []).all(func(fighter): return fighter.id != enemy.id),
		"next bout excludes the deceased starter")
	camp.advance_day()
	camp.advance_day()
	var store: Store = state.saves
	_expect(store.save_slot("rival-death", camp)["ok"], "save campaign after rival death and replenishment")
	var restored := store.load_slot("rival-death")
	_expect(restored["ok"], "reload campaign after rival death")
	if not restored["ok"]:
		return
	var loaded: CampManager = restored["camp"]
	var report: Dictionary = loaded.match_history.back()["debrief"]
	_expect(enemy.name in report["rival_fallen"] and report["rival_recruits"].size() == 1,
		"debrief preserves the actual rival casualty and recruitment")
	var living: Array = loaded.get_rival_house(house_id)["roster"]
	_expect(living.all(func(row): return row["id"] != enemy.id) and living.back()["id"] == recruit_id,
		"loaded roster excludes the dead and preserves the recruit")
	_expect(loaded.get_rival_fallen(house_id).size() == 1, "rival casualty archive survives save/load")

	var inspector := preload("res://scripts/rival_inspector.gd").new(loaded.get_rival_house(house_id), loaded.get_rival_fallen(house_id))
	root.add_child(inspector)
	var memorial_visible := false
	for label: Label in inspector.find_children("*", "Label", true, false):
		if enemy.name in label.text and "Deceased" in label.text:
			memorial_visible = true
	_expect(memorial_visible, "Circuit inspector marks the rival as deceased")
	inspector.queue_free()
	var directory := preload("res://scripts/faction_directory.gd").new(loaded.rival_houses, loaded.rival_fallen)
	root.add_child(directory)
	var picker := directory.find_child("FactionPicker", true, false) as OptionButton
	for index in picker.item_count:
		var entry: Variant = picker.get_item_metadata(index)
		if entry is Dictionary and entry["id"] == house_id:
			picker.item_selected.emit(index)
			break
	var details := directory.find_child("FactionDetails", true, false) as RichTextLabel
	_expect(enemy.name + "  ·  Deceased" in details.text, "Faction Directory displays the recorded death")
	directory.queue_free()
	await process_frame


func _check_directory(screen: Control, camp: CampManager) -> void:
	var handbook := _find_button(screen, "HANDBOOK & MEMORIAL")
	_expect(handbook != null, "handbook navigation exists")
	if handbook == null:
		return
	handbook.pressed.emit()
	var open := _find_button(screen, "FACTIONS & REGIONS")
	_expect(open != null and open.is_visible_in_tree(), "faction directory is visible in handbook")
	if open == null:
		return
	var before := JSON.stringify(Snapshot.encode(camp))
	open.pressed.emit()
	await process_frame
	var window := screen.get_node_or_null("FactionDirectory") as Window
	_expect(window != null and window.visible, "directory opens")
	if window == null:
		return
	var picker := window.find_child("FactionPicker", true, false) as OptionButton
	var details := window.find_child("FactionDetails", true, false) as RichTextLabel
	_expect(picker != null and details != null, "directory has a picker and details")
	if picker != null and details != null:
		var inspected := 0
		for index in picker.item_count:
			if picker.is_item_separator(index):
				continue
			picker.select(index)
			picker.item_selected.emit(index)
			_expect(picker.get_item_text(index) in details.text, "directory details match selection")
			inspected += 1
		_expect(inspected == camp.rival_houses.size() + RegionsData.REGION_ORDER.size(), "every house and region is inspectable")
		picker.select(1)
		picker.item_selected.emit(1)
		_expect("Disciplined Formation" in details.text and "Iron Legion" in details.text, "Rome shows its perk and associated houses")
	_expect(JSON.stringify(Snapshot.encode(camp)) == before, "inspection does not change the campaign")
	window.close_requested.emit()
	await process_frame


func _check_save_ui(screen: Control, state: Node) -> void:
	var save := _find_button(screen, "SAVE CAMPAIGN") as MenuButton
	_expect(save != null, "camp save button is available")
	if save == null:
		return
	save.about_to_popup.emit()
	_expect(save.get_popup().item_count == 3, "exactly three player save slots")
	save.get_popup().id_pressed.emit(0)
	var confirm: ConfirmationDialog
	for child in screen.get_children():
		if child is ConfirmationDialog and child.title == "Overwrite campaign":
			confirm = child
			break
	_expect(confirm != null, "occupied slot shows confirmation")
	if confirm == null:
		return
	var previous: Dictionary = state.saves.load_slot("slot-1")
	_expect(previous["ok"] and previous["camp"].rival_houses[0]["name"] == "Campaign-local baseline", "opening confirmation does not overwrite")
	confirm.confirmed.emit()
	await process_frame
	var replaced: Dictionary = state.saves.load_slot("slot-1")
	_expect(replaced["ok"] and replaced["camp"].rival_houses[0]["name"] == HousesData.HOUSES[0]["name"], "confirming overwrites the slot")


func _check_header_layout(resolution: Vector2i) -> void:
	var viewport := SubViewport.new()
	viewport.size = resolution
	root.add_child(viewport)
	var screen := load("res://scenes/camp_screen.tscn").instantiate() as Control
	viewport.add_child(screen)
	await process_frame
	await process_frame
	var header := screen.find_child("CampHeader", true, false) as HBoxContainer
	var actions := screen.find_child("CampHeaderActions", true, false) as HBoxContainer
	_expect(screen.size == Vector2(resolution), "camp viewport is %s" % resolution)
	_expect(header != null and actions != null, "camp header is present")
	if header != null and actions != null:
		_check_row(header)
		_check_row(actions)
		var height := 0.0
		for child in actions.get_children():
			var button := child as Button
			_expect(not button.flat, "header actions draw their background and border")
			var frame := button.get_theme_stylebox("normal")
			var font := button.get_theme_font("font")
			var font_size := button.get_theme_font_size("font_size")
			var text_width := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			_expect(button.size.x >= text_width + frame.get_minimum_size().x, "button fits text and horizontal padding at %s" % resolution)
			_expect(button.size.y >= font.get_height(font_size) + frame.get_minimum_size().y, "button fits text and vertical padding")
			_expect(height == 0.0 or height == button.size.y, "all actions share one height")
			_expect(absf(button.get_global_rect().get_center().y - header.get_global_rect().get_center().y) <= 1.0, "action is centered in header")
			for state in ["normal", "hover", "pressed", "disabled", "focus"]:
				_expect(button.has_theme_stylebox_override(state), "header action has a %s style" % state)
			height = button.size.y
	viewport.queue_free()
	await process_frame


func _check_row(row: Container) -> void:
	var right := row.get_global_rect().position.x
	for control: Control in row.get_children():
		var bounds := control.get_global_rect()
		_expect(bounds.position.x >= right and row.get_global_rect().encloses(bounds), "header elements fit without overlap")
		right = bounds.end.x


func _find_button(screen: Control, label: String) -> Button:
	for button in screen.find_children("*", "Button", true, false):
		if button.text == label:
			return button
	return null


func _fighter_names(fighters: Array) -> Array[String]:
	var result: Array[String] = []
	for fighter in fighters:
		result.append(fighter.name)
	return result


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)
