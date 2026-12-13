extends SceneTree

const CampManagerScript := preload("res://scripts/camp_manager.gd")
const CombatEngineScript := preload("res://scripts/combat_engine.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var camp = CampManagerScript.new(901)
	camp.seed_founding_roster()
	_check(camp.get_roster().size() == 4, "founding roster")
	_check(camp.lineup_gladiators().size() == 4, "founding lineup")
	var second_id: String = camp.lineup[1]
	camp.move_lineup(0, 1)
	_check(camp.lineup[0] == second_id, "lineup reorder")
	var fighter = camp.get_roster()[0]
	var train_result: Dictionary = camp.train(fighter, "str")
	_check(bool(train_result.get("ok", false)), "training")
	var rest_result: Dictionary = camp.rest(fighter)
	_check(bool(rest_result.get("ok", false)), "rest")
	var batch: Array = camp.scout_region("britain", 2)
	_check(batch.size() == 2, "scout reports")
	_check(camp.report_days_left(batch[0]) == 3, "report expiry")
	var sign_result: Dictionary = camp.sign_recruit(batch[0])
	_check(bool(sign_result.get("ok", false)), "sign recruit")
	_check(camp.get_roster().size() == 5, "signed roster")
	var entry: Dictionary = camp.enter_tournament(0)
	_check(bool(entry.get("ok", false)), "enter bronze tournament")
	_check(not camp.pending_match.is_empty(), "pending match")
	var engine = CombatEngineScript.new(55)
	var player_team: Array = camp.pending_match.get("player", [])
	var enemy_team: Array = camp.pending_match.get("enemy", [])
	_check(engine.setup(player_team, enemy_team, str(camp.pending_match.get("enemy_name", "Enemy"))), "combat setup")
	engine.start()
	var guard := 0
	while not engine.is_finished and guard < 40:
		engine.advance_round()
		guard += 1
	_check(engine.is_finished, "combat finished")
	var summary: Dictionary = camp.resolve_match(engine.result)
	_check(summary.has("message"), "match resolved")
	_check(camp.match_history.size() == 1, "match history")
	_check(camp.day == 2, "day advanced after match")
	var camp2 = CampManagerScript.new(902)
	camp2.seed_founding_roster()
	var expiring: Array = camp2.scout_region("siam", 1)
	_check(expiring.size() == 1, "expiry report created")
	for _day in 3:
		camp2.advance_day()
	_check(camp2.get_recruits().is_empty(), "scout reports expire")
	var sell_target = camp2.get_roster()[0]
	var gold_before: int = camp2.gold
	var roster_before: int = camp2.get_roster().size()
	var sold: Dictionary = camp2.sell_gladiator(sell_target)
	_check(bool(sold.get("ok", false)), "sell fighter")
	_check(camp2.gold > gold_before, "sell adds gold")
	_check(camp2.get_roster().size() == roster_before - 1, "sell removes fighter")
	print("CAMP CHECK: PASS gold=%d rep=%d roster=%d day=%d memorial=%d" % [
		camp.gold,
		camp.reputation,
		camp.get_roster().size(),
		camp.day,
		camp.memorial.size(),
	])
	quit(0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		printerr("CAMP CHECK: FAIL - " + what)
		quit(1)
