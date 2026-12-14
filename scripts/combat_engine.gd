class_name CombatEngine
extends RefCounted

## 4v4 arena auto-battler. The UI advances one round at a time so Surrender
## can interrupt the fight. Every active fighter keeps non-zero hit/crit odds.

const Tactics := preload("res://scripts/tactics.gd")
const ArenaData := preload("res://scripts/arena_conditions.gd")
const TacticalData := preload("res://scripts/tactical_roles.gd")
const MAX_ROUNDS := 6
const ROUND_SECONDS := 30.0
const POSITIONS := ["Front", "Front", "Mid", "Back"]
const ROLE_PEAKS := {
	"Iron Wall": "WALL OF SHIELDS",
	"Reaper": "REAPER'S MARK",
	"Viper": "VIPER STRIKE",
	"Harrier": "HARRIER'S HUNT",
}
const INJURY_NAMES := ["Deep cut", "Cracked ribs", "Torn shoulder", "Bad knee", "Concussion"]


class Combatant:
	var gladiator
	var side: String
	var slot: int
	var position: String
	var lane: String = "center"
	var tactical_slot: String = "frontline_center"
	var role_id: String = "Duelist"
	var role_data: Dictionary = {}
	var affinity: int = 3
	var role_power: float = 0.9
	var role_risk: float = 1.1
	var max_hp: int
	var hp: int
	var guard: int = 0
	var bleed: int = 0
	var disrupted: int = 0
	var alive: bool = true
	var damage_done: int = 0
	var hits: int = 0
	var crits: int = 0
	var kills: int = 0

	func _init(source, team_side: String, index: int) -> void:
		gladiator = source
		side = team_side
		slot = index
		tactical_slot = str(gladiator.tactical_slot)
		if tactical_slot.is_empty():
			tactical_slot = str(TacticalData.default_slots()[index])
		position = str(TacticalData.POSITION_BY_ROW.get(TacticalData.slot_row(tactical_slot), "Front"))
		lane = TacticalData.slot_lane(tactical_slot)
		role_id = gladiator.combat_role()
		role_id = TacticalData.resolve_role_for_slot(role_id, tactical_slot, str(gladiator.role))
		gladiator.tactical_role = role_id
		role_data = TacticalData.get_role(role_id)
		affinity = gladiator.role_affinity_for(role_id)
		role_power = 0.6 + affinity * 0.1
		role_risk = 1.3 - affinity * 0.06
		max_hp = int(62 + gladiator.get_stat("vit") * 1.15 + gladiator.get_stat("str") * 0.35)
		hp = max_hp

	func is_active() -> bool:
		return alive and hp > 0

	func hp_ratio() -> float:
		return float(maxi(hp, 0)) / float(maxi(max_hp, 1))


var player_team: Array = []
var enemy_team: Array = []
var match_log: Array[Dictionary] = []
var highlights: Array[Dictionary] = []
var intensity: float = 10.0
var round_number: int = 0
var is_finished: bool = false
var surrender_used: bool = false
var enemy_name: String = "Challengers"
var player_name: String = "Your ludus"
var player_tactic: String = "balanced"
var arena_condition: Dictionary = {}
var crowd_favor: float = 0.0
var result: Dictionary = {}

var _rng := RandomNumberGenerator.new()
var _thumb: String = ""
var _crowd_50 := false
var _crowd_80 := false


func _init(seed_value: int = 0) -> void:
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value


func setup(player_gladiators: Array, enemy_gladiators: Array, opponent_name: String = "Challengers", condition: Dictionary = {}) -> bool:
	if player_gladiators.size() < 4 or enemy_gladiators.size() < 4:
		return false
	player_team.clear()
	enemy_team.clear()
	match_log.clear()
	highlights.clear()
	is_finished = false
	surrender_used = false
	_thumb = ""
	result = {}
	round_number = 0
	intensity = 10.0
	crowd_favor = 0.0
	_crowd_50 = false
	_crowd_80 = false
	enemy_name = opponent_name
	player_tactic = "balanced"
	arena_condition = condition.duplicate(true) if not condition.is_empty() else ArenaData.get_condition("packed_sand")
	for index in 4:
		if player_gladiators[index] == null or enemy_gladiators[index] == null:
			return false
		player_team.append(Combatant.new(player_gladiators[index], "player", index))
		enemy_team.append(Combatant.new(enemy_gladiators[index], "enemy", index))
	return true


func start() -> void:
	match_log.clear()
	highlights.clear()
	if player_team.is_empty() or enemy_team.is_empty():
		_finish("invalid", false)
		return
	_push_event([], "The gate rises. Four enter the sand.", "system")
	_push_event([], "%s versus %s." % [_team_label("player"), enemy_name], "system")
	_push_event([], "Arena: %s — %s" % [
		str(arena_condition.get("name", "Packed Sand")),
		str(arena_condition.get("description", "")),
	], "system")
	if _roman_formation("player"):
		_push_event([], "Rome's disciplined formation locks shields: +5% hit and -5% incoming while two or more Romans stand.", "guard")


func set_player_tactic(plan_id: String) -> bool:
	if not Tactics.is_valid(plan_id):
		return false
	player_tactic = plan_id
	return true


func set_player_slot(fighter_id: String, slot: String) -> bool:
	if not slot in TacticalData.SLOTS:
		return false
	var mover = null
	for combatant in player_team:
		if str(combatant.gladiator.id) == fighter_id:
			mover = combatant
			break
	if mover == null:
		return false
	var occupant = null
	for combatant in player_team:
		if combatant != mover and combatant.tactical_slot == slot:
			occupant = combatant
			break
	var old_slot: String = mover.tactical_slot
	if occupant != null:
		occupant.tactical_slot = old_slot
		occupant.gladiator.tactical_slot = old_slot
		occupant.position = str(TacticalData.POSITION_BY_ROW.get(TacticalData.slot_row(old_slot), "Front"))
		occupant.lane = TacticalData.slot_lane(old_slot)
		occupant.role_id = TacticalData.resolve_role_for_slot(str(occupant.role_id), old_slot, str(occupant.gladiator.role))
		occupant.gladiator.tactical_role = occupant.role_id
		occupant.role_data = TacticalData.get_role(occupant.role_id)
		occupant.affinity = occupant.gladiator.role_affinity_for(occupant.role_id)
		occupant.role_power = 0.6 + occupant.affinity * 0.1
		occupant.role_risk = 1.3 - occupant.affinity * 0.06
	mover.tactical_slot = slot
	mover.position = str(TacticalData.POSITION_BY_ROW.get(TacticalData.slot_row(slot), "Front"))
	mover.lane = TacticalData.slot_lane(slot)
	mover.gladiator.tactical_slot = slot
	mover.role_id = TacticalData.resolve_role_for_slot(str(mover.role_id), slot, str(mover.gladiator.role))
	mover.gladiator.tactical_role = mover.role_id
	mover.role_data = TacticalData.get_role(mover.role_id)
	mover.affinity = mover.gladiator.role_affinity_for(mover.role_id)
	mover.role_power = 0.6 + mover.affinity * 0.1
	mover.role_risk = 1.3 - mover.affinity * 0.06
	return true


func set_player_role(fighter_id: String, role_id: String) -> bool:
	if not TacticalData.is_valid_role(role_id):
		return false
	for combatant in player_team:
		if str(combatant.gladiator.id) == fighter_id:
			var row_id := TacticalData.slot_row(combatant.tactical_slot)
			if not role_id in TacticalData.roles_for_row(row_id):
				return false
			combatant.gladiator.tactical_role = role_id
			combatant.role_id = role_id
			combatant.role_data = TacticalData.get_role(role_id)
			combatant.affinity = combatant.gladiator.role_affinity_for(role_id)
			combatant.role_power = 0.6 + combatant.affinity * 0.1
			combatant.role_risk = 1.3 - combatant.affinity * 0.06
			return true
	return false


func _player_plan() -> Dictionary:
	return Tactics.get_plan(player_tactic)


func _plan_value(key: String) -> float:
	return float(_player_plan().get(key, 0.0))


func advance_round() -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if is_finished:
		return events
	round_number += 1
	var condition_mult := float(arena_condition.get("intensity", 1.0))
	intensity = clampf(intensity + _rng.randf_range(0.5, 2.0) * condition_mult, 0.0, 100.0)
	_push_event(events, "-- ROUND %d --" % round_number, "system")

	for team_index in 2:
		var team: Array = player_team if team_index == 0 else enemy_team
		for combatant in team:
			combatant.guard = 0
			if combatant.is_active() and combatant.bleed > 0:
				var bleed_damage := mini(combatant.bleed, combatant.hp)
				combatant.hp -= bleed_damage
				combatant.bleed = maxi(0, combatant.bleed - 2)
				_push_event(events, "%s bleeds for %d." % [_name_of(combatant), bleed_damage], "enemy", false, "", {
					"target_side": combatant.side,
					"target_id": str(combatant.gladiator.id),
					"target_hp": maxi(combatant.hp, 0),
					"target_max_hp": combatant.max_hp,
					"target_alive": combatant.is_active(),
				})
				if combatant.hp <= 0:
					combatant.alive = false
					_push_event(events, "%s collapses from blood loss." % _name_of(combatant), "death", true, "BLEED OUT")
	if _team_active("player") == 0 or _team_active("enemy") == 0:
		var player_down := _team_active("player") == 0
		var enemy_down := _team_active("enemy") == 0
		if player_down and enemy_down:
			_finish("draw", false)
		elif enemy_down:
			_finish("victory", true)
		else:
			_finish("defeat", false)
		return events

	var order: Array = []
	for combatant in _all_active():
		order.append({
			"combatant": combatant,
			"initiative": combatant.gladiator.get_stat("agi") + combatant.gladiator.get_stat("mor") * 0.25 + _rng.randf_range(0.0, 12.0) + float(combatant.role_data.get("initiative", 0.0)) * 100.0 * combatant.role_power,
		})
	order.sort_custom(func(a, b): return a["initiative"] > b["initiative"])

	for entry in order:
		if is_finished:
			break
		var actor = entry["combatant"]
		if not actor.is_active():
			continue
		if _team_active(_opposing(actor.side)) == 0 or _team_active(actor.side) == 0:
			break
		_take_action(actor, events)
		_check_finish(events)
	if not is_finished and round_number >= MAX_ROUNDS:
		_finish_by_points(events)
	return events


func surrender() -> Dictionary:
	if is_finished:
		return result
	surrender_used = true
	intensity = clampf(intensity + 14.0, 0.0, 100.0)
	var thumb_up_chance := clampf(0.78 - intensity * 0.006, 0.15, 0.8)
	var spare := _rng.randf() < thumb_up_chance
	var events: Array[Dictionary] = []
	for combatant in player_team:
		if spare:
			combatant.alive = true
			combatant.hp = maxi(1, combatant.hp)
			combatant.bleed = 0
		else:
			combatant.hp = 0
			combatant.alive = false
	_thumb = "up" if spare else "down"
	if spare:
		_push_event(events, "The lanista raises a hand. The crowd turns thumbs up. All four leave the sand alive, but the loss stands.", "highlight", true, "THUMB UP")
	else:
		_push_event(events, "The crowd turns thumbs down. The gate does not open for the fallen.", "highlight", true, "THUMB DOWN")
	_finish("surrender_spared" if spare else "surrender_executed", false)
	result["surrender"] = true
	result["thumb"] = _thumb
	result["thumb_up_chance"] = snappedf(thumb_up_chance, 0.01)
	return result


func get_team_state(side: String) -> Array[Dictionary]:
	var team: Array = player_team if side == "player" else enemy_team
	var state: Array[Dictionary] = []
	for combatant in team:
		state.append({
			"id": combatant.gladiator.id,
			"name": combatant.gladiator.name,
			"role": combatant.gladiator.role,
			"region": combatant.gladiator.region,
			"position": combatant.position,
			"lane": combatant.lane,
			"slot": combatant.tactical_slot,
			"tactical_role": combatant.role_id,
			"role_data": combatant.role_data.duplicate(true),
			"affinity": combatant.affinity,
			"role_power": combatant.role_power,
			"role_risk": combatant.role_risk,
			"hp": maxi(combatant.hp, 0),
			"max_hp": combatant.max_hp,
			"alive": combatant.is_active(),
			"kills": combatant.kills,
			"damage": combatant.damage_done,
			"bleed": combatant.bleed,
			"stats": combatant.gladiator.stats.duplicate(),
			"traits": combatant.gladiator.traits.duplicate(),
			"age": combatant.gladiator.age,
			"stars": combatant.gladiator.star_rating(),
			"fatigue": combatant.gladiator.fatigue,
			"fatigue_state": combatant.gladiator.fatigue_state(),
			"fatigue_penalty": combatant.gladiator.fatigue_penalty_text(),
			"personal_info": combatant.gladiator.personal_info.duplicate(),
		})
	return state


func get_intensity() -> int:
	return int(round(intensity))


func get_crowd_favor() -> int:
	return int(round(crowd_favor))


func get_arena_condition() -> Dictionary:
	return arena_condition.duplicate(true)


func _favor_bonus(side: String) -> float:
	var favor := crowd_favor if side == "player" else -crowd_favor
	if favor <= 0.0:
		return 0.0
	return clampf(favor / 100.0, 0.0, 1.0) * 0.06


func _shift_favor(delta: float, events: Array[Dictionary]) -> void:
	crowd_favor = clampf(crowd_favor + delta, -100.0, 100.0)
	var magnitude := absf(crowd_favor)
	if not _crowd_50 and magnitude >= 50.0:
		_crowd_50 = true
		var favored := player_name if crowd_favor > 0.0 else enemy_name
		_push_event(events, "The crowd swings behind %s." % favored, "highlight", true, "CROWD SURGE")
	if not _crowd_80 and magnitude >= 80.0:
		_crowd_80 = true
		var favored := player_name if crowd_favor > 0.0 else enemy_name
		_push_event(events, "The mob is roaring for %s." % favored, "highlight", true, "CROWD FRENZY")


func _take_action(actor, events: Array[Dictionary]) -> void:
	var role := str(actor.gladiator.role)
	var disrupted_penalty := 0.06 if actor.disrupted > 0 else 0.0
	if actor.disrupted > 0:
		actor.disrupted -= 1
	var peak := _rng.randf() < _peak_chance(actor)
	var peak_title := str(ROLE_PEAKS.get(role, "PEAK PLAY")) if peak else ""

	var guard_chance: float = 0.24 + actor.gladiator.get_stat("mor") * 0.001
	if actor.side == "player":
		guard_chance += _plan_value("guard")
	if _roman_formation(actor.side):
		guard_chance += 0.05
	guard_chance += float(arena_condition.get("guard", 0.0))
	guard_chance += _favor_bonus(actor.side) * 0.5
	if role == "Iron Wall" and not peak and _rng.randf() < _chance(guard_chance):
		actor.guard = 1
		intensity = clampf(intensity + 1.0, 0.0, 100.0)
		_shift_favor(0.4 if actor.side == "player" else -0.4, events)
		_push_event(events, "%s plants a shield and weathers the storm." % _name_of(actor), "guard")
		return

	var target = _choose_target(actor)
	if target == null:
		return
	var chaos := _chaos_factor()
	var hit_chance := _hit_chance(actor, target) - disrupted_penalty
	if _rng.randf() > clampf(hit_chance * chaos, 0.03, 0.97):
		_push_event(events, "%s slips aside %s's strike." % [_name_of(target), _name_of(actor)], "miss")
		intensity = clampf(intensity + 0.5, 0.0, 100.0)
		_shift_favor(-0.7 if actor.side == "player" else 0.7, events)
		return

	var damage := _roll_damage(actor, target, peak)
	var crit := _rng.randf() < _crit_chance(actor, target, chaos)
	if crit:
		damage = int(round(damage * _rng.randf_range(1.55, 2.2)))
		actor.crits += 1
		intensity = clampf(intensity + 3.5, 0.0, 100.0)

	if peak:
		match role:
			"Iron Wall":
				actor.guard = 1
				damage += 4
			"Reaper":
				damage = int(round(damage * 1.3))
			"Viper":
				target.bleed = maxi(target.bleed, 5)
			"Harrier":
				damage += 6
		peak_title = str(ROLE_PEAKS.get(role, "PEAK PLAY"))

	if actor.side == "player" and _plan_value("bleed") > 0.0 and _rng.randf() < _plan_value("bleed"):
		target.bleed = maxi(target.bleed, 4)
		peak_title = peak_title if peak_title != "" else "DIRTY CUT"

	var trait_title := _trait_peak(actor, peak or crit)
	if trait_title != "":
		peak_title = trait_title

	var applied := _apply_damage(actor, target, damage, peak_title)
	if not applied.get("hit", false):
		return

	var target_name: String = applied.get("target_name", _name_of(target))
	var amount: int = int(applied.get("amount", damage))
	var killed: bool = bool(applied.get("killed", false))
	var event_title := peak_title
	if killed:
		if target.hp <= 0 and applied.get("overkill", false) and peak_title == "":
			event_title = "HEART SHOT"
		elif peak_title == "":
			event_title = "KILL"
	elif crit and amount >= int(target.max_hp * 0.3) and peak_title == "":
		event_title = "BRUTAL CRIT"
	var is_highlight := event_title != "" or amount >= int(target.max_hp * 0.35)
	if not str(applied.get("intercepted_by", "")).is_empty():
		_push_event(events, "%s steps into the blow meant for %s." % [str(applied.get("intercepted_by", "")), _name_of(target)], "highlight", true, "INTERCEPT")
	if bool(applied.get("guard_broken", false)):
		_push_event(events, "%s breaks the guard." % _name_of(actor), "highlight", true, "GUARD BROKEN")
	_push_event(
		events,
		"%s hits %s for %d%s." % [
			_name_of(actor),
			target_name,
			amount,
			" in a devastating blow" if crit else "",
		],
		"crit" if crit else "hit",
		is_highlight,
		event_title,
		{
			"amount": amount,
			"target_side": str(applied.get("target_side", target.side)),
			"target_id": str(applied.get("target_id", target.gladiator.id)),
			"target_hp": int(applied.get("target_hp", target.hp)),
			"target_max_hp": int(applied.get("target_max_hp", target.max_hp)),
			"target_alive": bool(applied.get("target_alive", target.is_active())),
			"crit": crit,
		}
	)
	if peak:
		intensity = clampf(intensity + 5.0, 0.0, 100.0)
	if actor.role_id == "Skirmisher" and _rng.randf() < float(actor.role_data.get("disrupt", 0.0)) * actor.role_power:
		target.disrupted = 1
		_push_event(events, "%s breaks %s's timing." % [_name_of(actor), target_name], "highlight", true, "TIMING BROKEN")
	var favor_delta := 1.0 + amount * 0.05 + (3.5 if crit else 0.0)
	if killed:
		favor_delta += 7.0
	_shift_favor(favor_delta if actor.side == "player" else -favor_delta, events)
	if killed:
		actor.kills += 1
		intensity = clampf(intensity + 8.0, 0.0, 100.0)
		_push_event(events, "%s falls. %s claims the kill." % [target_name, _name_of(actor)], "death", true, event_title if event_title != "" else "KILL")
		if str(actor.gladiator.role) == "Showman" or actor.gladiator.has_trait("Showman"):
			intensity = clampf(intensity + 4.0, 0.0, 100.0)


func _apply_damage(attacker, target, damage: int, peak_title: String) -> Dictionary:
	var intercepted_by := ""
	if target.side != attacker.side and target.position != "Front":
		var wall = _find_bodyguard(target.side, target)
		if wall != null:
			var intercept_chance: float = float(wall.role_data.get("intercept", wall.role_data.get("cover", 0.18))) * wall.role_power
			if _rng.randf() < clampf(intercept_chance, 0.12, 0.6):
				intercepted_by = _name_of(wall)
				target = wall
	var guard_broken := false
	if target.guard > 0:
		var guard_pen: float = float(attacker.role_data.get("guard_pen", 0.0)) * attacker.role_power
		guard_broken = guard_pen > 0.0
		damage = int(round(damage * clampf(0.55 + guard_pen, 0.55, 0.85)))
		target.guard = 0
	damage = maxi(1, damage)
	var before: int = target.hp
	var overkill: bool = before >= target.max_hp * 0.9 and damage >= target.max_hp
	target.hp -= damage
	attacker.damage_done += damage
	attacker.hits += 1
	var killed: bool = target.hp <= 0
	if killed:
		target.hp = 0
		target.alive = false
	return {
		"hit": true,
		"amount": damage,
		"killed": killed,
		"overkill": overkill,
		"intercepted_by": intercepted_by,
		"guard_broken": guard_broken,
		"target_name": _name_of(target),
		"target_id": str(target.gladiator.id),
		"target_side": target.side,
		"target_hp": maxi(target.hp, 0),
		"target_max_hp": target.max_hp,
		"target_alive": target.is_active(),
	}


func _choose_target(attacker):
	var foes := _living(_opposing(attacker.side))
	if foes.is_empty():
		return null
	if attacker.side == "player" and bool(_player_plan().get("flank", false)):
		var flank := _filter_positions(foes, ["Back", "Mid"])
		if not flank.is_empty():
			return flank[_rng.randi_range(0, flank.size() - 1)]
	var pool: Array = []
	match attacker.role_id:
		"Breaker", "Bulwark", "Interceptor":
			pool = _filter_position(foes, "Front")
		"Duelist":
			pool = _filter_position(foes, "Front")
			if pool.is_empty():
				pool = foes
		"Flanker":
			pool = _filter_positions(foes, ["Mid", "Back"])
			if _rng.randf() < 0.45:
				var lane_exposed := _filter_lane(pool, attacker.lane)
				if not lane_exposed.is_empty():
					pool = lane_exposed
		"Skirmisher":
			pool = _filter_position(foes, "Mid")
		"Marksman":
			pool = _filter_positions(foes, ["Mid", "Back"])
		"Aegis", "Warden":
			pool = foes
	if pool.is_empty():
		pool = foes
	if attacker.role_id in ["Duelist", "Marksman"] and _rng.randf() < 0.35:
		var same_lane := _filter_lane(pool, attacker.lane)
		if not same_lane.is_empty():
			pool = same_lane
	return pool[_rng.randi_range(0, pool.size() - 1)]


func _find_bodyguard(side: String, protected):
	var team: Array = player_team if side == "player" else enemy_team
	for combatant in team:
		if combatant == protected or not combatant.is_active():
			continue
		if combatant.role_id in ["Interceptor", "Aegis"]:
			return combatant
	return null


func _filter_lane(foes: Array, lane: String) -> Array:
	var result: Array = []
	for foe in foes:
		if foe.lane == lane:
			result.append(foe)
	return result


func _filter_position(foes: Array, position: String) -> Array:
	var result: Array = []
	for foe in foes:
		if foe.position == position:
			result.append(foe)
	return result


func _filter_positions(foes: Array, positions: Array) -> Array:
	var result: Array = []
	for foe in foes:
		if foe.position in positions:
			result.append(foe)
	return result


func _hit_chance(attacker, target) -> float:
	var base: float = 0.60
	base += (attacker.gladiator.get_stat("skl") - target.gladiator.get_stat("agi")) * 0.005
	base += attacker.gladiator.get_stat("mor") * 0.001
	base += float(arena_condition.get("hit", 0.0))
	base += _favor_bonus(attacker.side)
	base -= attacker.gladiator.fatigue_accuracy_penalty()
	base += target.gladiator.fatigue_evasion_penalty()
	base += float(attacker.role_data.get("hit", 0.0)) * attacker.role_power
	if attacker.lane != target.lane:
		base += float(target.role_data.get("flank_vulnerability", 0.0)) * target.role_risk
	if target.role_id == "Bulwark" and target.position == "Front" and attacker.position == "Front":
		base -= 0.08
	if attacker.role_id == "Marksman" and target.position == "Front":
		base -= float(attacker.role_data.get("close_penalty", 0.0)) * attacker.role_risk
	if attacker.role_id == "Flanker" and target.position != "Front":
		base += 0.04 * attacker.role_power
	if attacker.side == "player":
		base += _plan_value("hit")
	if _roman_formation(attacker.side):
		base += 0.05
	match str(attacker.gladiator.role):
		"Viper":
			base += 0.06
		"Harrier":
			base += 0.04
		"Iron Wall":
			base -= 0.03
	match target.position:
		"Front":
			base += 0.04
		"Back":
			base -= 0.08
	return clampf(base, 0.04, 0.96)


func _crit_chance(attacker, target, chaos: float) -> float:
	var base: float = 0.05 + attacker.gladiator.get_stat("skl") * 0.0018 + attacker.gladiator.get_stat("agi") * 0.0012
	base += float(arena_condition.get("crit", 0.0))
	base += _favor_bonus(attacker.side) * 0.35
	base -= attacker.gladiator.fatigue_accuracy_penalty() * 0.35
	base += float(attacker.role_data.get("crit", 0.0)) * attacker.role_power
	base += float(target.role_data.get("incoming_crit", 0.0)) * target.role_risk
	if attacker.role_id == "Marksman" and target.position != "Front":
		base += 0.04 * attacker.role_power
	if attacker.side == "player":
		base += _plan_value("crit")
	if str(attacker.gladiator.role) == "Viper":
		base += 0.06
	if str(attacker.gladiator.role) == "Reaper":
		base += 0.03
	return clampf(base * chaos, 0.03, 0.58)


func _roll_damage(attacker, target, peak: bool) -> int:
	var base: float = 7.0 + attacker.gladiator.get_stat("str") * 0.17 + attacker.gladiator.get_stat("skl") * 0.07
	base *= 1.0 + maxf(0.0, float(round_number - 1)) * 0.07
	base *= float(arena_condition.get("damage", 1.0))
	base *= attacker.gladiator.fatigue_damage_multiplier()
	base *= 1.0 + _favor_bonus(attacker.side) * 0.8
	base *= float(attacker.role_data.get("damage", 1.0)) * (1.0 + (attacker.role_power - 1.0) * 0.5)
	base *= 1.0 + float(target.role_data.get("incoming_damage", 0.0)) * target.role_risk
	if attacker.role_id == "Marksman" and target.position != "Front":
		base *= float(attacker.role_data.get("backline_damage", 1.0))
	if attacker.role_id == "Flanker" and target.position != "Front":
		base *= 1.0 + float(attacker.role_data.get("backline_pressure", 0.0)) * attacker.role_power
	if target.role_id == "Bulwark" and attacker.position == "Front" and attacker.lane == target.lane:
		base *= 1.0 - 0.16 * target.role_power
	if _team_has_role(target.side, "Warden") and target.role_id != "Warden":
		base *= 0.97
	if attacker.side == "player":
		base *= 1.0 + _plan_value("damage")
	if target.side == "player":
		base *= 1.0 + _plan_value("incoming")
	if _roman_formation(target.side):
		base *= 0.95
	match str(attacker.gladiator.role):
		"Iron Wall":
			base *= 0.78
		"Reaper":
			base *= 1.24
		"Viper":
			base *= 0.98
		"Harrier":
			base *= 0.9
	if attacker.position == "Front":
		base *= 1.05
	elif attacker.position == "Back":
		base *= 0.9
	if target.position == "Back":
		base *= 0.92
	if target.gladiator.get_stat("vit") > 60:
		base *= 0.95
	if peak:
		base *= 1.12
	return maxi(1, int(round(base + _rng.randf_range(-2.0, 3.0))))


func _chaos_factor() -> float:
	var roll := _rng.randf()
	if roll < 0.06:
		return _rng.randf_range(0.55, 1.55)
	if roll < 0.22:
		return _rng.randf_range(0.8, 1.25)
	return _rng.randf_range(0.93, 1.08)


func _peak_chance(actor) -> float:
	return clampf(0.05 + actor.gladiator.get_stat("mor") * 0.0008, 0.05, 0.14)


func _trait_peak(actor, dramatic: bool) -> String:
	if not dramatic:
		return ""
	for trait_name in ["Showman", "Lucky", "Grim", "Opportunist", "Iron Jaw"]:
		if actor.gladiator.has_trait(trait_name) and _rng.randf() < 0.3:
			return "TRAIT PEAK: " + trait_name.to_upper()
	return ""


func _chance(value: float) -> float:
	return clampf(value, 0.03, 0.97)


func _check_finish(events: Array[Dictionary]) -> void:
	if _team_active("enemy") == 0:
		_finish("victory", true)
	elif _team_active("player") == 0:
		_finish("defeat", false)


func _finish_by_points(events: Array[Dictionary]) -> void:
	var player_hp := _team_hp_ratio("player")
	var enemy_hp := _team_hp_ratio("enemy")
	if is_equal_approx(player_hp, enemy_hp):
		_finish("draw", false)
	else:
		_finish("timeout", player_hp > enemy_hp)


func _finish(outcome: String, player_won: bool) -> void:
	if is_finished:
		return
	is_finished = true
	var closing := "The arena erupts."
	if not player_won:
		if outcome == "surrender_spared":
			closing = "The crowd has spoken. The gate opens."
		elif outcome == "draw":
			closing = "The bout ends with no victor."
		else:
			closing = "The sand drinks its due."
	_push_event([], "%s ends. %s" % [
		"Victory" if player_won else ("Draw" if outcome == "draw" else "Defeat"),
		closing,
	], "system")
	var player_dead: Array[String] = []
	var enemy_dead: Array[String] = []
	for combatant in player_team:
		if not combatant.is_active():
			player_dead.append(str(combatant.gladiator.id))
	for combatant in enemy_team:
		if not combatant.is_active():
			enemy_dead.append(str(combatant.gladiator.id))
	result = {
		"outcome": outcome,
		"player_won": player_won,
		"rounds": round_number,
		"intensity": get_intensity(),
		"surrender": surrender_used,
		"thumb": _thumb,
		"player_tactic": player_tactic,
		"crowd_favor": get_crowd_favor(),
		"arena": arena_condition.duplicate(true),
		"enemy_name": enemy_name,
		"player_dead_ids": player_dead,
		"enemy_dead_ids": enemy_dead,
		"player": _team_payload(player_team),
		"enemy": _team_payload(enemy_team),
		"log": match_log.duplicate(true),
		"highlights": highlights.duplicate(true),
	}


func _team_payload(team: Array) -> Array[Dictionary]:
	var payload: Array[Dictionary] = []
	for combatant in team:
		payload.append({
			"id": str(combatant.gladiator.id),
			"name": str(combatant.gladiator.name),
			"role": str(combatant.gladiator.role),
			"position": combatant.position,
			"lane": combatant.lane,
			"slot": combatant.tactical_slot,
			"tactical_role": combatant.role_id,
			"role_data": combatant.role_data.duplicate(true),
			"affinity": combatant.affinity,
			"role_power": combatant.role_power,
			"role_risk": combatant.role_risk,
			"hp": maxi(combatant.hp, 0),
			"max_hp": combatant.max_hp,
			"alive": combatant.is_active(),
			"kills": combatant.kills,
			"damage": combatant.damage_done,
			"hits": combatant.hits,
			"crits": combatant.crits,
			"stats": combatant.gladiator.stats.duplicate(),
			"traits": combatant.gladiator.traits.duplicate(),
			"age": combatant.gladiator.age,
			"stars": combatant.gladiator.star_rating(),
			"fatigue": combatant.gladiator.fatigue,
			"fatigue_state": combatant.gladiator.fatigue_state(),
			"fatigue_penalty": combatant.gladiator.fatigue_penalty_text(),
			"personal_info": combatant.gladiator.personal_info.duplicate(),
		})
	return payload


func _team_active(side: String) -> int:
	var count := 0
	var team: Array = player_team if side == "player" else enemy_team
	for combatant in team:
		if combatant.is_active():
			count += 1
	return count


func _team_hp_ratio(side: String) -> float:
	var team: Array = player_team if side == "player" else enemy_team
	var total := 0.0
	for combatant in team:
		total += combatant.hp_ratio()
	return total / maxf(team.size(), 1)


func _all_active() -> Array:
	var result: Array = []
	for combatant in player_team + enemy_team:
		if combatant.is_active():
			result.append(combatant)
	return result


func _living(side: String) -> Array:
	var result: Array = []
	var team: Array = player_team if side == "player" else enemy_team
	for combatant in team:
		if combatant.is_active():
			result.append(combatant)
	return result


func _opposing(side: String) -> String:
	return "enemy" if side == "player" else "player"


func _roman_formation(side: String) -> bool:
	var team: Array = player_team if side == "player" else enemy_team
	var romans := 0
	for combatant in team:
		if combatant.is_active() and str(combatant.gladiator.region) == "rome":
			romans += 1
	return romans >= 2


func _team_label(side: String) -> String:
	if side == "player":
		return player_name
	return enemy_name


func _team_has_role(side: String, role_id: String) -> bool:
	var team: Array = player_team if side == "player" else enemy_team
	for combatant in team:
		if combatant.is_active() and combatant.role_id == role_id:
			return true
	return false


func _name_of(combatant) -> String:
	return str(combatant.gladiator.name)


func _push_event(events: Array[Dictionary], text: String, tone: String = "normal", highlight: bool = false, title: String = "", extra: Dictionary = {}) -> Dictionary:
	var event := {
		"text": text,
		"bbcode": _event_bbcode(text, title, highlight),
		"tone": tone,
		"highlight": highlight,
		"title": title,
		"round": round_number,
	}
	event.merge(extra, true)
	match_log.append(event)
	events.append(event)
	if highlight:
		highlights.append(event)
		intensity = clampf(intensity + 2.0, 0.0, 100.0)
	return event


func _event_bbcode(text: String, title: String, highlight: bool) -> String:
	var result := text
	var friendly := "#9dbb85"
	var rival := "#d58a72"
	var move_color := "#e8cf8f"
	var all_names: Array[String] = []
	for combatant in player_team:
		all_names.append(str(combatant.gladiator.name))
	for combatant in enemy_team:
		all_names.append(str(combatant.gladiator.name))
	all_names.sort_custom(func(a, b): return a.length() > b.length())
	for fighter_name in all_names:
		if fighter_name.is_empty() or not result.contains(fighter_name):
			continue
		var is_player := false
		for combatant in player_team:
			if str(combatant.gladiator.name) == fighter_name:
				is_player = true
				break
		var color := friendly if is_player else rival
		result = result.replace(fighter_name, "[color=%s][b]%s[/b][/color]" % [color, fighter_name])
	if result.contains("your ludus"):
		result = result.replace("your ludus", "[color=%s][b]YOUR LUDUS[/b][/color]" % friendly)
	for proc in ["INTERCEPT", "GUARD BROKEN", "TIMING BROKEN", "CROWD SURGE", "CROWD FRENZY", "WALL OF SHIELDS", "REAPER'S MARK", "VIPER STRIKE", "HARRIER'S HUNT", "THUMB UP", "THUMB DOWN", "KILL", "BRUTAL CRIT", "HEART SHOT"]:
		result = result.replace(proc, "[color=%s][b]%s[/b][/color]" % [move_color, proc])
	if not title.is_empty() and highlight:
		result = "[color=%s][b]%s[/b][/color]  %s" % [move_color, title, result]
	return result
