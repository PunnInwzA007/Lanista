extends SceneTree

const ScoutManagerScript := preload("res://scripts/scout_manager.gd")
const CombatEngineScript := preload("res://scripts/combat_engine.gd")
const TacticalData := preload("res://scripts/tactical_roles.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scout = ScoutManagerScript.new(77)
	scout.select_region("rome")
	var player: Array = scout.scout(4).duplicate()
	scout.select_region("germania")
	var enemy: Array = scout.scout(4).duplicate()
	var test_roles := ["Breaker", "Duelist", "Marksman", "Warden"]
	var test_slots: Array[String] = TacticalData.default_slots()
	for index in 4:
		player[index].tactical_slot = test_slots[index]
		player[index].tactical_role = test_roles[index]
	var engine = CombatEngineScript.new(123)
	var arena := ArenaConditions.get_condition("blood_slick")
	var ok: bool = engine.setup(player, enemy, "Rhine Wolves", arena)
	if not ok:
		printerr("COMBAT CHECK: FAIL setup")
		quit(1)
		return
	if str(engine.get_arena_condition().get("id", "")) != "blood_slick":
		printerr("COMBAT CHECK: FAIL arena condition")
		quit(1)
		return
	engine.start()
	var affinity_probe = engine.player_team[0]
	var probe_role := str(affinity_probe.role_id)
	affinity_probe.gladiator.role_affinity[probe_role] = 1
	engine.set_player_role(str(affinity_probe.gladiator.id), probe_role)
	var low_power := float(affinity_probe.role_power)
	affinity_probe.gladiator.role_affinity[probe_role] = 5
	engine.set_player_role(str(affinity_probe.gladiator.id), probe_role)
	var high_power := float(affinity_probe.role_power)
	if high_power <= low_power:
		printerr("COMBAT CHECK: FAIL affinity scaling")
		quit(1)
		return
	var team_state: Array = engine.get_team_state("player")
	var role_map_ok := true
	var lane_map_ok := true
	for entry in team_state:
		if str(entry.get("tactical_role", "")) == "":
			role_map_ok = false
		if str(entry.get("lane", "")) == "":
			lane_map_ok = false
	if not role_map_ok or not lane_map_ok:
		printerr("COMBAT CHECK: FAIL role/lane payload")
		quit(1)
		return
	var live_role_ok := engine.set_player_role(str(player[0].id), "Interceptor")
	var live_slot_ok := engine.set_player_slot(str(player[0].id), "backline_right")
	if not live_role_ok or not live_slot_ok:
		printerr("COMBAT CHECK: FAIL live formation controls")
		quit(1)
		return
	var formation_logged := false
	for event in engine.match_log:
		if "disciplined formation" in str(event.get("text", "")).to_lower():
			formation_logged = true
	print("COMBAT CHECK: Rome regions=%s formation=%s logged=%s" % [
		str(player.map(func(g): return g.region)),
		engine._roman_formation("player"),
		formation_logged,
	])
	if not formation_logged:
		printerr("COMBAT CHECK: FAIL Rome formation not active")
		quit(1)
		return
	engine.set_player_tactic("iron_guard")
	var guard := 0
	while not engine.is_finished and guard < 40:
		if guard == 1:
			engine.set_player_tactic("flank_blitz")
		engine.advance_round()
		guard += 1
	if not engine.is_finished:
		printerr("COMBAT CHECK: FAIL did not finish")
		quit(1)
		return
	var result: Dictionary = engine.result
	if not result.has("arena") or not result.has("crowd_favor"):
		printerr("COMBAT CHECK: FAIL arena/favor result missing")
		quit(1)
		return
	var colored_log := false
	for event in engine.match_log:
		if "[color=" in str(event.get("bbcode", "")) and "[b]" in str(event.get("bbcode", "")):
			colored_log = true
			break
	if not colored_log:
		printerr("COMBAT CHECK: FAIL colored BBCode log missing")
		quit(1)
		return
	print("COMBAT CHECK: outcome=%s rounds=%d intensity=%d dead=%d tactic=%s arena=%s favor=%d" % [
		result.get("outcome", "?"),
		result.get("rounds", -1),
		result.get("intensity", -1),
		result.get("player_dead_ids", []).size(),
		result.get("player_tactic", "?"),
		result.get("arena", {}).get("name", "?"),
		result.get("crowd_favor", 0),
	])
	var second = CombatEngineScript.new(321)
	second.setup(player, enemy, "Test")
	second.start()
	second.advance_round()
	var surrender_result: Dictionary = second.surrender()
	if not surrender_result.has("thumb"):
		printerr("COMBAT CHECK: FAIL surrender missing thumb")
		quit(1)
		return
	print("COMBAT CHECK: surrender thumb=%s outcome=%s" % [surrender_result.get("thumb"), surrender_result.get("outcome")])
	var saw_up := false
	var saw_down := false
	for seed_value in range(1, 31):
		var trial = CombatEngineScript.new(seed_value)
		trial.setup(player, enemy, "Test")
		trial.start()
		trial.intensity = 85.0
		var trial_result: Dictionary = trial.surrender()
		if str(trial_result.get("thumb", "")) == "up":
			saw_up = true
			if trial_result.get("player_dead_ids", []).size() != 0:
				printerr("COMBAT CHECK: FAIL thumb up has deaths")
				quit(1)
				return
		elif str(trial_result.get("thumb", "")) == "down":
			saw_down = true
			if trial_result.get("player_dead_ids", []).size() != 4:
				printerr("COMBAT CHECK: FAIL thumb down not all dead")
				quit(1)
				return
	print("COMBAT CHECK: thumb outcomes up=%s down=%s" % [saw_up, saw_down])
	var forced = CombatEngineScript.new(888)
	forced.setup(player, enemy, "Test")
	forced.start()
	for combatant in forced.player_team:
		combatant.hp = 0
		combatant.alive = false
	forced.advance_round()
	if not forced.is_finished or bool(forced.result.get("player_won", true)) or str(forced.result.get("thumb", "x")) != "":
		printerr("COMBAT CHECK: FAIL normal defeat triggered a thumb or did not finish")
		quit(1)
		return
	print("COMBAT CHECK: normal defeat has no thumb roll")
	var surge_engine = CombatEngineScript.new(999)
	surge_engine.setup(player, enemy, "Surge Test")
	surge_engine.start()
	var surge_events: Array[Dictionary] = []
	surge_engine._shift_favor(55.0, surge_events)
	var surge_seen := false
	for event in surge_events:
		if str(event.get("title", "")) == "CROWD SURGE":
			surge_seen = true
			break
	if not surge_seen:
		printerr("COMBAT CHECK: FAIL crowd surge highlight missing")
		quit(1)
		return
	print("COMBAT CHECK: crowd surge highlight=%s favor=%d" % [surge_seen, surge_engine.get_crowd_favor()])
	quit(0)
