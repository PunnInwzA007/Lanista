extends SceneTree

const Store := preload("res://scripts/campaign_saves.gd")
const Snapshot := preload("res://scripts/campaign_snapshot.gd")

var _failures := 0
var _directory := "user://save-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var state = root.get_node("GameState")
	var store := Store.new(_directory)
	_check_bout_lifecycle()
	state.saves = store
	state.start_new_campaign("Ludus Ω", "patron", "veterans", 2026)
	var camp: CampManager = state.camp
	_expect(camp.starting_budget_id == "patron", "campaign budget fixture")
	camp.upgrade_scout()
	camp.scout_region("siam", 2)
	camp.move_tactical_fighter(camp.lineup[0], "backline_left")
	camp.set_tactical_posture("flank_blitz")
	camp.list_gladiator(camp.get_roster()[7], 1)
	camp.get_roster()[4].add_injury("Bruised ribs", 3)
	camp.get_roster()[4].gain_exp(137)
	camp.get_roster()[4].fatigue = 70
	camp.upgrade_facility("training_yard")
	_expect(camp.accept_calendar_event(camp.event_on_day(camp.day)["id"])["ok"], "scheduled bout fixture")
	var active_ids := camp.lineup.duplicate()
	var combatants: Array[Dictionary] = []
	for id in active_ids:
		combatants.append({"id": id, "alive": id != active_ids.back(), "hp": 50, "max_hp": 50})
	var launch := camp.launch_pending_match()
	camp.resolve_match(launch["bout"]["bout_id"], {
		"player_won": true, "player": combatants, "enemy_name": "Test rivals",
		"highlights": [
			{"round": 1, "text": "The crowd roars.", "title": "CROWD SURGE"},
			{"round": 2, "text": "The line breaks a guard.", "title": "GUARD BROKEN"},
			{"round": 3, "text": "A shield catches the strike.", "title": "INTERCEPT"},
			{"round": 4, "text": "A gladiator falls.", "tone": "death"},
		],
	})
	var report: Dictionary = camp.match_history.back()["debrief"]
	_expect(report["moments"].map(func(item): return item["round"]) == [2, 3, 4],
		"debrief keeps up to three significant engine highlights in round order")
	_expect(camp.pending_match.is_empty() and not camp.tournament.is_empty(), "bracket waiting on replacement")
	_expect(camp.memorial.size() == 1 and camp.circuit["wins"] == 1, "career and standings fixture")
	_expect(state.save_slot("between-rounds")["ok"], "save without a prepared next bout")
	_expect(store.load_slot("between-rounds")["ok"], "load bracket awaiting a replacement")
	camp.toggle_lineup(camp.get_roster()[5])
	_expect(camp.prepare_pending_match()["ok"], "prepare replacement lineup")

	var expected := JSON.stringify(Snapshot.encode(camp), "", true, true)
	var saved: Dictionary = state.save_slot("slot-1")
	_expect(saved["ok"], saved["message"])
	var slots := store.list_slots()
	_expect(slots.size() == 2, "list both saved slots")
	if slots.size() == 2:
		_expect(slots[1]["house_name"] == "Ludus Ω" and slots[1]["day"] == camp.day, "slot metadata")
	var loaded: Dictionary = state.load_slot("slot-1")
	_expect(loaded["ok"], loaded["message"])
	if loaded["ok"]:
		var restored: CampManager = state.camp
		_expect(restored != camp, "load installs a new campaign")
		_expect(JSON.stringify(Snapshot.encode(restored), "", true, true) == expected, "complete JSON round trip")
		for fighter in restored.pending_match["player"]:
			_expect(fighter == restored.find_gladiator(fighter.id), "pending players share roster identity")
		camp.advance_day()
		restored.advance_day()
		camp.scout_region("britain", 2)
		restored.scout_region("britain", 2)
		_expect(JSON.stringify(Snapshot.encode(restored), "", true, true) ==
			JSON.stringify(Snapshot.encode(camp), "", true, true), "both RNG streams and ID counters continue")
		restored.house_name = "Overwritten"
		_expect(state.save_slot("slot-1")["ok"], "overwrite existing slot")
		_expect(store.list_slots().back().get("house_name") == "Overwritten", "overwrite appears in listing")

	var current: CampManager = state.camp
	var posture := current.tactical_posture
	current.tactical_posture = "invalid"
	_expect(not state.save_slot("slot-1")["ok"], "invalid campaign cannot replace a slot")
	current.tactical_posture = posture
	_expect(store.list_slots().back().get("house_name") == "Overwritten", "failed save keeps the previous slot")
	_expect(not state.load_slot("absent")["ok"], "missing slot")
	_expect(not state.save_slot("../outside")["ok"], "reject path traversal")
	_expect(not state.save_slot("nul")["ok"], "reject Windows device name")
	_write_fixture("broken", "{")
	_expect(not state.load_slot("broken")["ok"], "reject truncated JSON")
	var document: Variant = JSON.parse_string(FileAccess.get_file_as_string(_directory.path_join("slot-1.json")))
	if document is Dictionary and not document.is_empty():
		document["format_version"] = 2
		_write_fixture("future", JSON.stringify(document))
		_expect(state.load_slot("future")["error"] == ERR_UNAVAILABLE, "reject unsupported format")
		document["format_version"] = Store.FORMAT_VERSION
		document["campaign"]["tournament"]["tier_index"] = 99
		_write_fixture("bad-bracket", JSON.stringify(document))
		_expect(not state.load_slot("bad-bracket")["ok"], "reject unsafe tournament index")
		document["campaign"]["tournament"]["tier_index"] = 0
		document["campaign"]["pending_match"]["player"][0] = "missing-fighter"
		_write_fixture("bad-reference", JSON.stringify(document))
		_expect(not state.load_slot("bad-reference")["ok"], "reject dangling bout reference")
	_expect(state.camp == current, "failed loads preserve the current campaign")
	_expect(store.list_slots().any(func(item): return item["slot"] == "broken" and not item["ok"]), "list corrupt slot safely")

	var menu := load("res://scenes/start_menu.tscn").instantiate() as Control
	root.add_child(menu)
	current_scene = menu
	var picker: MenuButton
	for button in menu.find_children("*", "MenuButton", true, false):
		if button.text == "LOAD CAMPAIGN":
			picker = button
	_expect(picker != null, "title menu exposes load")
	if picker != null:
		picker.about_to_popup.emit()
		for index in picker.get_popup().item_count:
			if "Overwritten" in picker.get_popup().get_item_text(index):
				picker.get_popup().id_pressed.emit(index)
				break
		await process_frame
		await process_frame
		_expect(current_scene != null and current_scene.scene_file_path == "res://scenes/camp_screen.tscn", "load opens camp")
		_expect(state.camp != current and state.camp.house_name == "Overwritten", "title menu installs slot")
		if current_scene != null:
			var debrief := current_scene.find_child("BoutDebriefCard", true, false) as Control
			_expect(debrief != null and debrief.is_visible_in_tree(), "latest debrief is present in the reloaded camp feed")
			if debrief != null:
				var lines: Array = debrief.find_children("*", "Label", true, false)
				_expect(lines.any(func(label): return "Round 4" in label.text and "A gladiator falls." in label.text),
					"camp card shows the actual round event")
				var action := debrief.find_children("*", "Button", true, false)[0] as Button
				action.pressed.emit()
				_expect(current_scene.get("_active_section") == "schedule", "debrief action opens the relevant camp section")
			for button in current_scene.find_children("*", "MenuButton", true, false):
				if button.text == "SAVE CAMPAIGN":
					button.about_to_popup.emit()
					button.get_popup().id_pressed.emit(1)
					break
			_expect(store.has_slot("slot-2"), "camp menu saves an empty slot")

		if current_scene != null and current_scene.scene_file_path == "res://scenes/camp_screen.tscn":
			change_scene_to_file("res://scenes/match_3col.tscn")
			await process_frame
			await process_frame
			_expect(current_scene != null and current_scene.get("_engine") != null, "restored bout starts")
			_expect(not state.save_slot("slot-3")["ok"], "cannot save during combat")
			_expect(not state.load_slot("slot-1")["ok"], "cannot load during combat")

	for filename in DirAccess.get_files_at(_directory):
		DirAccess.remove_absolute(_directory.path_join(filename))
	DirAccess.remove_absolute(_directory)
	print("SAVE CHECK: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(int(_failures > 0))


func _check_bout_lifecycle() -> void:
	var camp := CampManager.new(442)
	camp.start_campaign("Bout lifecycle", "standard", "rookies")
	var event := camp.event_on_day(camp.day)
	_expect(camp.accept_calendar_event(event["id"])["ok"], "prepare lifecycle fixture")
	var first_id: String = camp.pending_match["bout_id"]
	var opponent_id: String = camp.pending_match["house_id"]
	var arena: Dictionary = camp.pending_match["arena"].duplicate(true)
	var starter := camp.lineup_gladiators()[0]
	starter.add_injury("Sore knee", 2)
	_expect(not camp.launch_pending_match()["ok"] and starter.name in camp.can_launch_pending_match()["message"],
		"launch blocks the injured prepared starter with a named reason")
	camp.bench_tactical_fighter(starter.id)
	var reserve := camp.get_roster()[4]
	camp.toggle_lineup(reserve)

	var legacy := Snapshot.encode(camp)
	legacy["pending_match"].erase("bout_id")
	var migrated := Snapshot.decode(legacy)
	_expect(migrated != null and migrated.pending_match["bout_id"] == first_id, "legacy prepared card gets its serial-based ID")

	var before := JSON.stringify(Snapshot.encode(camp))
	_expect(not camp.resolve_match(first_id, {})["ok"] and JSON.stringify(Snapshot.encode(camp)) == before,
		"unlaunched bout cannot settle")
	var launch := camp.launch_pending_match()
	_expect(launch["ok"], "eligible replacement lineup launches")
	if not launch["ok"]:
		return
	var card: Dictionary = launch["bout"]
	_expect(card["bout_id"] == first_id and card["house_id"] == opponent_id and card["arena"] == arena,
		"lineup change keeps the same prepared opponent, arena and bout ID")
	_expect(reserve in card["player"] and starter not in card["player"], "launch uses the current lineup")
	_expect(not camp.launch_pending_match()["ok"], "already launched card cannot launch twice")
	var result := _winning_result(card)
	var wrong_lineup := result.duplicate(true)
	wrong_lineup["player"][0]["id"] = starter.id
	_expect(not camp.resolve_match(first_id, wrong_lineup)["ok"], "wrong participants cannot settle the bout")
	var wrong_casualty := result.duplicate()
	wrong_casualty["enemy_dead_ids"] = ["unrelated-rival"]
	_expect(not camp.resolve_match(first_id, wrong_casualty)["ok"], "unrelated rival cannot be reported as a casualty")
	_expect(camp.resolve_match(first_id, result)["ok"], "valid result settles")
	_expect(camp.match_history.size() == 1 and camp.day == 2 and reserve.fights == 1 and starter.fights == 0,
		"one settlement advances the day and only updates actual participants")

	var encoded := Snapshot.encode(camp)
	var older := encoded.duplicate(true)
	older["match_history"][0].erase("debrief")
	_expect(Snapshot.decode(older) != null, "older match history without a debrief still loads")
	_expect(encoded["match_history"].size() == 1 and encoded["match_history"][0]["bout_id"] == first_id,
		"one debrief per settled bout")
	var reloaded := Snapshot.decode(encoded)
	_expect(reloaded != null, "next prepared card survives reload")
	if reloaded == null:
		return
	var second_launch := reloaded.launch_pending_match()
	_expect(second_launch["ok"], "reload can launch the next card")
	if not second_launch["ok"]:
		return
	var second: Dictionary = second_launch["bout"]
	_expect(second["bout_id"] != first_id, "next bout receives a new ID")
	var after := JSON.stringify(Snapshot.encode(reloaded))
	_expect(not reloaded.resolve_match(first_id, result)["ok"] and JSON.stringify(Snapshot.encode(reloaded)) == after,
		"replayed result cannot mutate the next launched bout after reload")


func _winning_result(card: Dictionary) -> Dictionary:
	var entries: Array[Dictionary] = []
	for fighter in card["player"]:
		entries.append({"id": fighter.id, "alive": true, "hp": 50, "max_hp": 50})
	return {"player_won": true, "player": entries, "enemy_name": card["enemy_name"]}


func _write_fixture(slot: String, contents: String) -> void:
	var file := FileAccess.open(_directory.path_join(slot + ".json"), FileAccess.WRITE)
	file.store_string(contents)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)
