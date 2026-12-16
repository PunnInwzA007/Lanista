extends SceneTree

const CampManagerScript := preload("res://scripts/camp_manager.gd")
const CombatEngineScript := preload("res://scripts/combat_engine.gd")
const TacticalData := preload("res://scripts/tactical_roles.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var camp = CampManagerScript.new(901)
	camp.seed_founding_roster()
	_check(camp.get_roster().size() == 8, "founding roster of eight")
	_check(camp.lineup.size() == 4, "four starters")
	_check(camp.get_roster().size() - camp.lineup.size() == 4, "four reserves")
	_check(camp.lineup_gladiators().size() == 4, "founding lineup")
	var veteran_camp = CampManagerScript.new(123)
	veteran_camp.start_campaign("Ludus Test", "patron", "veterans")
	_check(veteran_camp.house_name == "Ludus Test", "custom house name")
	_check(veteran_camp.gold == 900, "patron treasury preset")
	_check(veteran_camp.get_roster().size() == 8, "start campaign roster")
	_check(veteran_camp.starting_tier == "veterans", "veteran tier preset")
	var rookie_camp = CampManagerScript.new(123)
	rookie_camp.start_campaign("Ludus Rookie", "scavenger", "rookies")
	var veteran_total := 0
	var rookie_total := 0
	for index in 8:
		veteran_total += veteran_camp.get_roster()[index].stat_total()
		rookie_total += rookie_camp.get_roster()[index].stat_total()
	_check(veteran_total > rookie_total, "veteran tier scales stats")
	_check(rookie_camp.gold == 250, "scavenger treasury preset")
	var tactical_slots: Array = camp.get_tactical_slots()
	_check(tactical_slots.size() == 9, "nine tactical slots")
	_check(camp.tactical_grid.size() == 4, "four occupied tactical slots")
	_check(TacticalData.ROLES.size() == 9, "nine tactical roles")
	for role_id in TacticalData.ROLES:
		var role: Dictionary = TacticalData.get_role(str(role_id))
		_check(not str(role.get("upside", "")).is_empty() and not str(role.get("downside", "")).is_empty(), "role upside/downside")
	var mover_id := str(camp.lineup[0])
	var open_slot := ""
	for entry in tactical_slots:
		if str(entry.get("fighter_id", "")).is_empty():
			open_slot = str(entry.get("slot", ""))
			break
	_check(not open_slot.is_empty(), "open tactical slot")
	var moved: Dictionary = camp.move_tactical_fighter(mover_id, open_slot)
	_check(bool(moved.get("ok", false)), "tactical grid movement")
	var invalid_role: Dictionary = camp.assign_tactical_role(mover_id, "Marksman")
	_check(not bool(invalid_role.get("ok", true)), "row locks invalid role")
	var role_result: Dictionary = camp.assign_tactical_role(mover_id, "Interceptor")
	_check(bool(role_result.get("ok", false)) and camp.find_gladiator(mover_id).combat_role() == "Interceptor", "valid row role assignment")
	var affinity_ok := true
	for athlete in camp.get_roster():
		if athlete.role_affinity.size() != 9:
			affinity_ok = false
		for role_id in TacticalData.ROLES:
			var affinity := athlete.role_affinity_for(str(role_id))
			if affinity < 1 or affinity > 5:
				affinity_ok = false
	_check(affinity_ok, "per-gladiator role affinities")
	var drag_camp = CampManagerScript.new(929)
	drag_camp.seed_founding_roster()
	var drag_reserve = drag_camp.get_roster()[4]
	var drag_starter = drag_camp.get_roster()[0]
	var drag_slot := str(drag_starter.tactical_slot)
	var put_result: Dictionary = drag_camp.put_fighter_in_slot(str(drag_reserve.id), drag_slot)
	_check(bool(put_result.get("ok", false)), "bench fighter dropped onto grid")
	_check(drag_camp.lineup.has(str(drag_reserve.id)) and not drag_camp.lineup.has(str(drag_starter.id)), "starter swapped to bench")
	var bench_result: Dictionary = drag_camp.bench_tactical_fighter(str(drag_reserve.id))
	_check(bool(bench_result.get("ok", false)) and drag_camp.lineup.size() == 3, "fighter dragged off grid to bench")
	var swap_target := str(camp.lineup[1])
	var mover_slot := str(camp.find_gladiator(mover_id).tactical_slot)
	var swap_before := str(camp.find_gladiator(swap_target).tactical_slot)
	_check(bool(camp.move_tactical_fighter(swap_target, mover_slot).get("ok", false)), "tactical swap")
	_check(camp.find_gladiator(swap_target).tactical_slot == mover_slot, "tactical swap lands")
	_check(camp.find_gladiator(mover_id).tactical_slot == swap_before, "tactical swap preserves occupant")
	_check(camp.tactical_grid.size() == 4, "tactical grid intact after swap")
	_check(bool(camp.set_tactical_posture("flank_blitz").get("ok", false)), "tactical posture")
	var scout_camp = CampManagerScript.new(909)
	scout_camp.seed_founding_roster()
	scout_camp.gold = 10000
	scout_camp.upgrade_scout()
	for level in range(1, 6):
		_check(scout_camp.scout_level == level, "scout level reached")
		var batch_range: Array = scout_camp.scout_batch_range()
		var scout_batch: Array = scout_camp.scout_region("rome")
		_check(scout_batch.size() >= int(batch_range[0]) and scout_batch.size() <= int(batch_range[1]), "scout batch size by level")
		var cap := float(CampManagerScript.SCOUT_STAR_CAPS[level])
		for prospect in scout_batch:
			_check(prospect.star_rating() <= cap + 0.01, "scout star cap by level")
		if level < 5:
			_check(bool(scout_camp.upgrade_scout().get("ok", false)), "paid scout upgrade")
	scout_camp.upgrade_facility("scout_hall")
	var hall_batch: Array = scout_camp.scout_region("rome")
	_check(not hall_batch.is_empty(), "scout hall run")
	_check(scout_camp.report_days_left(hall_batch[0]) == CampManagerScript.REPORT_DAYS + 1, "scout hall extends reports")
	var trade_camp = CampManagerScript.new(919)
	trade_camp.seed_founding_roster()
	trade_camp.gold = 5000
	_check(trade_camp.get_transfer_market().size() == 4, "transfer market populated")
	var trade_reserve = trade_camp.get_roster()[4]
	var asking := trade_camp.market_value(trade_reserve)
	_check(asking > 0, "market value guide")
	_check(bool(trade_camp.list_gladiator(trade_reserve, asking).get("ok", false)), "list reserve for sale")
	_check(not bool(trade_camp.list_gladiator(trade_camp.get_roster()[0], asking).get("ok", true)), "starter cannot be listed")
	for _day in 40:
		trade_camp.advance_day()
		if not trade_camp.get_transfer_offers().is_empty():
			break
	_check(not trade_camp.get_transfer_offers().is_empty(), "rival offer arrives")
	var gold_before_sale: int = trade_camp.gold
	var transfer_offer: Dictionary = trade_camp.get_transfer_offers()[0]
	_check(bool(trade_camp.accept_transfer_offer(str(transfer_offer.get("id", ""))).get("ok", false)), "accept transfer offer")
	_check(trade_camp.gold > gold_before_sale, "transfer sale pays gold")
	var roster_before_buy: int = trade_camp.get_roster().size()
	var market_entry: Dictionary = trade_camp.get_transfer_market()[0]
	var buy_result: Dictionary = trade_camp.buy_market_gladiator(str(market_entry.get("gladiator").id))
	_check(bool(buy_result.get("ok", false)), "buy rival-house gladiator")
	_check(trade_camp.get_roster().size() == roster_before_buy + 1, "transfer buy joins roster")
	var fatigue_camp = CampManagerScript.new(606)
	fatigue_camp.seed_founding_roster()
	var tired = fatigue_camp.get_roster()[4]
	tired.fatigue = 35
	_check(tired.fatigue_state() == "Tired", "tired fatigue state")
	_check(tired.fatigue_accuracy_penalty() > 0.0, "tired accuracy penalty")
	_check(tired.fatigue_damage_multiplier() < 1.0, "tired damage penalty")
	tired.fatigue = 70
	_check(tired.fatigue_state() == "Exhausted", "exhausted fatigue state")
	_check(tired.fatigue_injury_multiplier() > 1.5, "exhausted injury risk")
	tired.fatigue = 90
	_check(not tired.is_available(), "exhausted deployment blocked")
	var blocked_lineup: Dictionary = fatigue_camp.toggle_lineup(tired)
	_check(not bool(blocked_lineup.get("ok", true)), "exhausted cannot join lineup")
	var second_id: String = camp.lineup[1]
	camp.move_lineup(0, 1)
	_check(camp.lineup[0] == second_id, "lineup reorder")
	var fighter = camp.get_roster()[0]
	_check(fighter.age >= 16, "age generated")
	_check(fighter.star_rating() >= 0.5 and fighter.star_rating() <= 5.0, "gladiator star rating")
	_check(not str(fighter.personal_info.get("origin", "")).is_empty(), "personal info generated")
	_check(camp.upkeep_cost() == 0, "daily upkeep removed")
	var standings: Array = camp.get_circuit_standings()
	_check(standings.size() == 9, "circuit has player plus eight houses")
	_check(int(standings[0].get("rank", 0)) == 1, "circuit standings ranked")
	var injury_seen := {"minor": false, "moderate": false, "severe": false}
	for _roll in 200:
		var injury: Dictionary = camp._roll_injury()
		var days := int(injury.get("days", 0))
		_check(days >= 2 and days <= 10, "injury recovery band")
		if days <= 3:
			injury_seen["minor"] = true
		elif days <= 6:
			injury_seen["moderate"] = true
		else:
			injury_seen["severe"] = true
	_check(injury_seen["minor"] and injury_seen["moderate"] and injury_seen["severe"], "all injury recovery bands")
	_check("2026" in camp.date_label(camp.day), "explicit calendar year")
	var month_context: Dictionary = camp.month_grid(camp.day)
	_check(int(month_context.get("year", 0)) == 2026, "calendar grid year")
	_check(int(month_context.get("month", 0)) == 12, "calendar grid month")
	var train_result: Dictionary = camp.train(fighter, "str")
	_check(bool(train_result.get("ok", false)), "training")
	var rest_result: Dictionary = camp.rest(fighter)
	_check(bool(rest_result.get("ok", false)), "rest")
	camp.upgrade_scout()
	var batch: Array = camp.scout_region("britain", 2)
	_check(batch.size() == 2, "scout reports")
	_check(camp.report_days_left(batch[0]) == 3, "report expiry")
	var sign_result: Dictionary = camp.sign_recruit(batch[0])
	_check(bool(sign_result.get("ok", false)), "sign recruit")
	_check(camp.get_roster().size() == 9, "signed roster")
	var upcoming: Array = camp.get_calendar_upcoming(5)
	_check(upcoming.size() >= 3, "calendar has upcoming offers")
	var previous_day := -1
	for offer in upcoming:
		var offer_day := int(offer.get("day", 0))
		if previous_day > 0:
			var gap := offer_day - previous_day
			_check(gap >= 4 and gap <= 7, "calendar bout spacing 4-7 days")
		previous_day = offer_day
	var first_offer: Dictionary = upcoming[0]
	_check(int(first_offer.get("purse", 0)) > 0, "calendar gold reward")
	_check(not str(first_offer.get("opponent_name", "")).is_empty(), "calendar opponent")
	var calendar_entry: Dictionary = camp.accept_calendar_event(str(first_offer.get("id", "")))
	_check(bool(calendar_entry.get("ok", false)), "accept scheduled tournament")
	_check(str(first_offer.get("status", "")) == "entered", "calendar offer marked entered")
	_check(not camp.pending_match.is_empty(), "pending match")
	_check(str(camp.pending_match.get("enemy_name", "")) == str(first_offer.get("opponent_name", "")), "calendar opponent reaches match")
	var first_house_id := str(first_offer.get("house_id", ""))
	_check(not first_house_id.is_empty(), "calendar offer assigned a rival house")
	camp.house_records[first_house_id]["rivalry"] = 2
	var pending_arena: Dictionary = camp.pending_match.get("arena", {})
	_check(not pending_arena.is_empty(), "bout assigns an arena condition")
	var engine = CombatEngineScript.new(55)
	var launch: Dictionary = camp.launch_pending_match()
	_check(launch["ok"], "launch prepared bout")
	var player_team: Array = camp.pending_match.get("player", [])
	var enemy_team: Array = camp.pending_match.get("enemy", [])
	for enemy in enemy_team:
		for stat_id in ["str", "agi", "vit", "skl", "mor"]:
			enemy.stats[stat_id] = 20
	_check(engine.setup(player_team, enemy_team, str(camp.pending_match.get("enemy_name", "Enemy")), pending_arena), "combat setup")
	_check(not engine.get_arena_condition().is_empty(), "combat receives arena condition")
	engine.start()
	var guard := 0
	while not engine.is_finished and guard < 40:
		engine.advance_round()
		guard += 1
	_check(engine.is_finished, "combat finished")
	var summary: Dictionary = camp.resolve_match(launch["bout"]["bout_id"], engine.result)
	_check(summary.has("message"), "match resolved")
	_check(camp.match_history.size() == 1, "match history")
	_check(int(summary.get("grudge_bonus", 0)) > 0, "rivalry pays a grudge purse")
	_check(int(camp.circuit.get("wins", 0)) >= 1, "circuit win recorded")
	_check(int(camp.house_records[first_house_id].get("losses", 0)) >= 1, "rival house loss recorded")
	_check(camp.day == 2, "day advanced after match")
	var facility_camp = CampManagerScript.new(404)
	facility_camp.seed_founding_roster()
	var facility_gold: int = facility_camp.gold
	var facility_result: Dictionary = facility_camp.upgrade_facility("training_yard")
	_check(bool(facility_result.get("ok", false)), "facility upgrade succeeds")
	_check(facility_camp.facility_level("training_yard") == 1, "facility level increases")
	_check(facility_camp.gold < facility_gold, "facility upgrade costs gold")
	var market_camp = CampManagerScript.new(405)
	market_camp.seed_founding_roster()
	market_camp.gold = 999
	var fee_candidate = market_camp.get_roster()[0]
	var fee_before: int = market_camp.sign_fee(fee_candidate)
	market_camp.upgrade_facility("market")
	_check(market_camp.sign_fee(fee_candidate) < fee_before, "market lowers sign fee")
	var exp_seen := false
	for survivor in camp.get_roster():
		if survivor.exp > 0 or survivor.upgrade_points > 0:
			exp_seen = true
			break
	_check(exp_seen, "match EXP awarded")
	var upgrade_target = camp.get_roster()[0]
	upgrade_target.gain_exp(100)
	var stat_before: int = upgrade_target.get_stat("agi")
	var upgrade_result: Dictionary = camp.spend_upgrade_point(upgrade_target, "agi")
	_check(bool(upgrade_result.get("ok", false)), "manual upgrade spends point")
	_check(upgrade_target.get_stat("agi") == stat_before + 1, "manual upgrade raises chosen stat")
	var camp2 = CampManagerScript.new(902)
	camp2.seed_founding_roster()
	var calendar_offers: Array = camp2.get_calendar_upcoming(3)
	_check(calendar_offers.size() >= 2, "calendar offers for skip")
	var future_offer: Dictionary = calendar_offers[1]
	var declined: Dictionary = camp2.decline_calendar_event(str(future_offer.get("id", "")))
	_check(bool(declined.get("ok", false)), "decline calendar offer")
	_check(str(future_offer.get("status", "")) == "declined", "declined status")
	var camp3 = CampManagerScript.new(903)
	camp3.seed_founding_roster()
	var today_offer: Dictionary = camp3.get_calendar_upcoming(1)[0]
	var gold_before_day: int = camp3.gold
	camp3.advance_day()
	_check(camp3.gold >= gold_before_day, "advancing day does not drain gold")
	_check(str(today_offer.get("status", "")) == "missed", "past scheduled offer marked missed")
	camp2.upgrade_scout()
	var expiring: Array = camp2.scout_region("siam", 1)
	_check(expiring.size() == 1, "expiry report created")
	for recruit in expiring:
		camp2.report_expiry[str(recruit.id)] = camp2.day - 1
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
