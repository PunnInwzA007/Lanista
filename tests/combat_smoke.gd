extends SceneTree

const ScoutManagerScript := preload("res://scripts/scout_manager.gd")
const CombatEngineScript := preload("res://scripts/combat_engine.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scout = ScoutManagerScript.new(77)
	scout.select_region("rome")
	var player: Array = scout.scout(4)
	scout.select_region("germania")
	var enemy: Array = scout.scout(4)
	var engine = CombatEngineScript.new(123)
	var ok: bool = engine.setup(player, enemy, "Rhine Wolves")
	if not ok:
		printerr("COMBAT CHECK: FAIL setup")
		quit(1)
		return
	engine.start()
	var guard := 0
	while not engine.is_finished and guard < 40:
		engine.advance_round()
		guard += 1
	if not engine.is_finished:
		printerr("COMBAT CHECK: FAIL did not finish")
		quit(1)
		return
	var result: Dictionary = engine.result
	print("COMBAT CHECK: outcome=%s rounds=%d intensity=%d dead=%d" % [
		result.get("outcome", "?"),
		result.get("rounds", -1),
		result.get("intensity", -1),
		result.get("player_dead_ids", []).size(),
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
	quit(0)
