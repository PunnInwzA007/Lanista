extends SceneTree

const CombatEngineScript := preload("res://scripts/combat_engine.gd")
const TacticalData := preload("res://scripts/tactical_roles.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var camp_scene = load("res://scenes/camp_screen.tscn").instantiate()
	root.add_child(camp_scene)
	current_scene = camp_scene
	await process_frame
	await process_frame
	await _capture("camp_main")
	var game_state = root.get_node_or_null("GameState")
	_expect(game_state != null, "GameState autoload")
	if game_state == null:
		quit(1)
		return
	var camp = game_state.camp
	_expect(camp.selected_region() == "rome", "camp starts on Rome")
	_expect(ThemeDB.get_default_theme().get_font_size("font_size", "TooltipLabel") == 9, "tooltip font compact")

	for section_label in ["SQUAD", "TACTICS", "TRAINING & MEDICAL", "SCOUTING & TRANSFERS", "SCHEDULE & CIRCUIT", "HANDBOOK & MEMORIAL"]:
		var nav := _find_button(section_label)
		_expect(nav != null, "sidebar section " + section_label)
		if nav != null:
			nav.pressed.emit()
			await process_frame
			await _capture("section_" + section_label.to_lower().replace(" ", "_").replace("&", "and"))
	await _capture("camp_main")
	var tactics_nav := _find_button("TACTICS")
	if tactics_nav != null:
		tactics_nav.pressed.emit()
		await process_frame
		var tactics_grid = camp_scene.get("_tactics_grid")
		_expect(tactics_grid != null and tactics_grid.get_child_count() == 9, "3x3 tactics grid")
		_expect(camp_scene.get("_tactics_roster").get_child_count() == camp.get_roster().size(), "tactics bench roster")
		var tactics_selected = camp_scene.get("_tactics_selected")
		if not str(tactics_selected).is_empty():
			var selected_fighter = camp.find_gladiator(str(tactics_selected))
			var selected_row := TacticalData.slot_row(str(selected_fighter.tactical_slot))
			var row_roles := TacticalData.roles_for_row(selected_row)
			_expect(row_roles.size() == 3, "row-locked role options")
			_expect(not selected_fighter.role_affinity_stars(selected_fighter.combat_role()).is_empty(), "role affinity stars")
			var drag_data := {"kind": "fighter", "fighter_id": str(selected_fighter.id), "origin": "slot", "slot": str(selected_fighter.tactical_slot)}
			_expect(camp_scene.can_drop_to_slot(drag_data, "backline_right"), "drag drop validation")
			var target_role := str(row_roles[row_roles.size() - 1])
			camp_scene._on_tactics_role(target_role)
			await process_frame
			_expect(camp.find_gladiator(str(tactics_selected)).combat_role() == target_role, "role button updates fighter")
	var scouting_nav := _find_button("SCOUTING & TRANSFERS")
	_expect(scouting_nav != null, "sidebar scouting navigation")
	if scouting_nav != null:
		scouting_nav.pressed.emit()
		await process_frame
	var hire_scout := _find_button("HIRE 80G")
	_expect(hire_scout != null, "paid scout hire control")
	if hire_scout != null:
		hire_scout.pressed.emit()
		await process_frame
		_expect(camp.scout_level == 1, "scout network hired")
	var britain := _find_button("Britain")
	_expect(britain != null, "Britain button")
	if britain != null:
		britain.pressed.emit()
		await process_frame
	_expect(camp.selected_region() == "britain", "region selection updates manager")
	_expect(str(camp_scene.get("_region_label").text) == "Britain", "region label updates")
	_expect(str(camp_scene.get("_scout_button").text).begins_with("SCOUT BRITAIN"), "scout button updates")

	var scout := _find_button_prefix("SCOUT BRITAIN")
	_expect(scout != null, "scout button exists")
	if scout != null:
		scout.pressed.emit()
		await process_frame
	_expect(camp.get_recruits().size() >= 2 and camp.get_recruits().size() <= 3, "level 1 scouts generate 2-3 reports")
	var scout_level_label = camp_scene.get("_scout_level_label")
	_expect(scout_level_label != null and "SCOUT Lv. 1" in scout_level_label.text, "scout level shown")
	var scout_upgrade := _find_button_prefix("UP ")
	_expect(scout_upgrade != null, "paid scout upgrade control")
	if scout_upgrade != null:
		scout_upgrade.pressed.emit()
		await process_frame
		_expect(camp.scout_level == 2, "scout level purchased in UI")
	_expect(_tooltip_count() >= 5, "camp tooltips present")
	var transfer_box = camp_scene.get("_transfer_box")
	_expect(transfer_box != null and transfer_box.get_child_count() > 0, "transfer market panel")
	var reserve_for_listing = null
	for athlete in camp.get_roster():
		if not camp.lineup.has(str(athlete.id)):
			reserve_for_listing = athlete
			break
	if reserve_for_listing != null:
		camp_scene._open_listing_popup(reserve_for_listing)
		await process_frame
		var listing_popup = camp_scene.get("_listing_popup")
		_expect(listing_popup != null and listing_popup.visible, "custom asking price popup")
		await _capture("listing_popup")
		if listing_popup != null:
			listing_popup.hide()
		await process_frame
	var handbook_nav := _find_button("HANDBOOK & MEMORIAL")
	_expect(handbook_nav != null, "sidebar handbook navigation")
	if handbook_nav != null:
		handbook_nav.pressed.emit()
		await process_frame
		var handbook_view = camp_scene.get("_section_views").get("handbook")
		_expect(handbook_view != null and handbook_view.visible, "handbook workspace opens")
	var training_nav := _find_button("TRAINING & MEDICAL")
	_expect(training_nav != null, "sidebar training navigation")
	if training_nav != null:
		training_nav.pressed.emit()
		await process_frame
		var facilities_box = camp_scene.get("_training_facilities")
		_expect(facilities_box != null and facilities_box.get_child_count() > 0, "facility upgrades in training workspace")
		var upgrade_button := _find_button_prefix("UP ")
		_expect(upgrade_button != null, "facility upgrade control exists")
		if upgrade_button != null:
			upgrade_button.pressed.emit()
			await process_frame
			_expect(camp.facility_level("training_yard") == 1, "facility upgrade purchased in UI")
	var schedule_nav := _find_button("SCHEDULE & CIRCUIT")
	_expect(schedule_nav != null, "sidebar schedule navigation")
	if schedule_nav != null:
		schedule_nav.pressed.emit()
		await process_frame
	var circuit_box = camp_scene.get("_circuit_box")
	_expect(circuit_box != null and circuit_box.get_child_count() > 0, "circuit standings in schedule workspace")
	var calendar_button := _find_button_prefix("MONTH CALENDAR")
	_expect(_find_button("SKIP") != null, "calendar skip control")
	_expect(calendar_button != null, "calendar button exists")
	if calendar_button != null:
		calendar_button.pressed.emit()
		await process_frame
		var calendar_popup = camp_scene.get("_calendar_popup")
		_expect(calendar_popup != null and calendar_popup.visible, "calendar popup opens")
		var year_found := false
		if calendar_popup != null:
			for node in calendar_popup.find_children("*", "Label", true, false):
				var label := node as Label
				if label != null and "2026" in label.text:
					year_found = true
					break
		_expect(year_found, "calendar shows explicit year")
		await _capture("calendar_popup")
		if calendar_popup != null:
			calendar_popup.hide()
		await process_frame
	await _capture("camp_scouted")

	var upcoming: Array = camp.get_calendar_upcoming(1)
	_expect(not upcoming.is_empty(), "calendar upcoming offer")
	var entry: Dictionary = camp.accept_calendar_event(str(upcoming[0].get("id", ""))) if not upcoming.is_empty() else {}
	_expect(bool(entry.get("ok", false)), "calendar tournament entry")
	_expect(not camp.pending_match.is_empty(), "pending match set")
	var blocked: Gladiator = camp.lineup_gladiators()[0]
	blocked.fatigue = Gladiator.FATIGUE_BLOCK_AT
	camp.state_changed.emit()
	var schedule := _find_button("SCHEDULE & CIRCUIT")
	if schedule != null:
		schedule.pressed.emit()
	await process_frame
	var blocked_fight := _find_button("FIGHT ROUND 1")
	var reason := camp_scene.find_child("BoutEligibility", true, false) as Label
	_expect(blocked_fight != null and blocked_fight.disabled, "Fight is disabled for an exhausted starter")
	_expect(reason != null and blocked.name in reason.text and "exhausted" in reason.text, "Fight explains the ineligibility")
	blocked.fatigue = 0
	camp.state_changed.emit()
	await process_frame
	var ready_fight := _find_button("FIGHT ROUND 1")
	_expect(ready_fight != null and not ready_fight.disabled, "Fight re-enables when the lineup is eligible")
	current_scene = null
	camp_scene.queue_free()
	await process_frame

	var match_scene = load("res://scenes/match_3col.tscn").instantiate()
	root.add_child(match_scene)
	current_scene = match_scene
	await process_frame
	await process_frame
	_expect(CombatEngineScript.MAX_ROUNDS <= 6, "match capped at 5-6 rounds")
	_expect(is_equal_approx(CombatEngineScript.ROUND_SECONDS, 30.0), "30-second round timer")
	await _capture("match_start")
	var engine = match_scene.get("_engine")
	_expect(engine != null, "engine exists")
	var live_tactics_button := _find_button("ADJUST FORMATION / ROLES")
	_expect(live_tactics_button != null, "live formation control")
	if live_tactics_button != null:
		live_tactics_button.pressed.emit()
		await process_frame
		var live_popup = match_scene.get("_live_tactics_popup")
		var live_grid = match_scene.get("_live_tactics_grid")
		_expect(live_popup != null and live_popup.visible, "live formation popup")
		_expect(live_grid != null and live_grid.get_child_count() == 9, "live 3x3 grid")
		await _capture("live_tactics")
		if live_popup != null:
			live_popup.hide()
		await process_frame
	_expect(camp.pending_match.get("arena", {}).size() > 0, "pending bout has arena condition")
	_expect(match_scene.get("_arena_label") != null and "ARENA" in match_scene.get("_arena_label").text, "arena condition shown")
	_expect(match_scene.get("_favor_label") != null, "crowd favor display exists")
	match_scene._intermission = 0.0
	var logged_before_round: int = int(match_scene._logged_events)
	match_scene._begin_round()
	_expect(match_scene._event_queue.size() > 1, "round events are queued for pacing")
	_expect(match_scene._logged_events <= logged_before_round + 2, "round events are not dumped at once")
	_expect(match_scene.get("_favor_label").text.length() > 0, "crowd favor updates")
	for queued_event in match_scene._event_queue:
		if queued_event.has("target_id"):
			var target_id := str(queued_event.get("target_id", ""))
			var target_card: Dictionary = match_scene._player_cards.get(target_id, {})
			if target_card.is_empty():
				target_card = match_scene._enemy_cards.get(target_id, {})
			if not target_card.is_empty():
				match_scene._apply_event_vitals(queued_event)
				_expect(int(target_card["hp_bar"].value) == int(queued_event.get("target_hp", -1)), "strike updates HP immediately")
				break
	var iron_guard := _find_button("Iron Guard")
	_expect(iron_guard != null, "tactic plan button exists")
	if iron_guard != null:
		iron_guard.pressed.emit()
		await process_frame
		_expect(str(engine.player_tactic) == "iron_guard", "mid-match tactic switch")
		_expect(iron_guard.button_pressed, "active tactic highlighted")
	var speed0 := _find_button("x0")
	var speed1 := _find_button("x1")
	var speed2 := _find_button("x2")
	var speed5 := _find_button("x5")
	var speed10 := _find_button("x10")
	_expect(speed0 != null and speed1 != null and speed2 != null and speed5 != null and speed10 != null, "all speed buttons exist")
	var gauge = match_scene.get("_round_gauge")
	_expect(gauge != null, "round gauge exists")
	if speed10 != null:
		speed10.pressed.emit()
		await process_frame
		_expect(is_equal_approx(match_scene._pace, 10.0), "x10 changes simulation rate")
		_expect(speed10.button_pressed, "x10 highlighted")
		var gauge_before: float = float(gauge.value)
		for _frame in 12:
			await process_frame
		_expect(float(gauge.value) < gauge_before, "round gauge drains")
	if speed0 != null:
		speed0.pressed.emit()
		await process_frame
		_expect(is_equal_approx(match_scene._pace, 0.0), "x0 pauses")
		_expect(speed0.button_pressed, "x0 highlighted")
		var elapsed_at_pause: float = match_scene._round_elapsed
		var gauge_at_pause: float = float(gauge.value)
		for _frame in 10:
			await process_frame
		_expect(is_equal_approx(match_scene._round_elapsed, elapsed_at_pause), "x0 freezes round progress")
		_expect(is_equal_approx(float(gauge.value), gauge_at_pause), "x0 freezes gauge")
	if speed1 != null:
		speed1.pressed.emit()
		await process_frame
		_expect(is_equal_approx(match_scene._pace, 1.0), "x1 resumes")
	if engine != null:
		if speed10 != null:
			speed10.pressed.emit()
		for _frame in 24:
			await process_frame
		await _capture("match_mid")
		match_scene._fast_forward_match()
		for _settle in 4:
			await process_frame
		_expect(engine.is_finished, "match finished")
		_expect(camp.match_history.size() == 1, "camp resolved match")
		_expect(_tooltip_count() >= 8, "match tooltips present")
		var result_overlay = match_scene.get("_result_overlay")
		_expect(result_overlay != null and result_overlay.visible, "post-match summary overlay")
		var result_body = match_scene.get("_result_body")
		_expect(result_body != null and "Purse" in result_body.text and "EXP" in result_body.text, "summary details populated")
		await _capture("match_end")
		var return_button := _find_button("RETURN TO CAMP")
		_expect(return_button != null, "return button exists")
		if return_button != null:
			return_button.pressed.emit()
			await process_frame
			await process_frame
			await process_frame
			_expect(current_scene != null and current_scene.name == "CampScreen", "return transitions to camp")
			await _capture("camp_returned")
			var returned_circuit := _find_button("CIRCUIT")
			if returned_circuit != null:
				returned_circuit.pressed.emit()
				await process_frame
				await _capture("circuit_popup_after")
				var returned_popup = current_scene.get("_circuit_popup")
				if returned_popup != null:
					returned_popup.hide()
				await process_frame
		if current_scene != null:
			current_scene.queue_free()
			current_scene = null
			await process_frame
		game_state.reset_camp(777)
		var surrender_camp = game_state.camp
		var surrender_offer: Array = surrender_camp.get_calendar_upcoming(1)
		var surrender_entry: Dictionary = surrender_camp.accept_calendar_event(str(surrender_offer[0].get("id", ""))) if not surrender_offer.is_empty() else {}
		_expect(bool(surrender_entry.get("ok", false)), "surrender tournament setup")
		var surrender_scene = load("res://scenes/match_3col.tscn").instantiate()
		root.add_child(surrender_scene)
		current_scene = surrender_scene
		await process_frame
		await process_frame
		var surrender_button := _find_button("SURRENDER")
		_expect(surrender_button != null, "surrender button exists")
		if surrender_button != null:
			surrender_button.pressed.emit()
			await process_frame
			var surrender_engine = surrender_scene.get("_engine")
			_expect(surrender_engine != null and bool(surrender_engine.result.get("surrender", false)), "surrender resolves")
			_expect(str(surrender_engine.result.get("thumb", "")) in ["up", "down"], "thumb roll produced")
			_expect(surrender_camp.match_history.size() == 1, "surrender applied to camp")
			await _capture("match_surrender")
	if _failures.is_empty():
		print("UI CHECK: PASS")
		quit(0)
	else:
		for failure in _failures:
			printerr("UI CHECK: FAIL - " + failure)
		quit(1)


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
	image.save_png(ProjectSettings.globalize_path("res://.godot/ui_%s.png" % label))


func _find_button(text: String) -> Button:
	for node in root.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and button.is_visible_in_tree() and button.text == text:
			return button
	return null


func _find_button_prefix(prefix: String) -> Button:
	for node in root.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and button.is_visible_in_tree() and button.text.begins_with(prefix):
			return button
	return null


func _expect(condition: bool, what: String) -> void:
	if not condition:
		_failures.append(what)


func _tooltip_count() -> int:
	var count := 0
	for node in root.find_children("*", "Control", true, false):
		var control := node as Control
		if control != null and not control.tooltip_text.is_empty():
			count += 1
	return count
