class_name MatchGoalTest
extends RefCounted
## 战斗节点目标：据点战 / 波次战 / 时代门控。


static func run_all() -> bool:
	var ok := true
	ok = _test_outpost_goal() and ok
	ok = _test_wave_goal() and ok
	ok = _test_age_gates_tower() and ok
	return ok


static func _test_outpost_goal() -> bool:
	var state := MatchState.new()
	state.battle_goal = MatchState.BattleGoal.OUTPOSTS
	state.outpost_count = 1
	var hall := ContentCatalog.town_hall()
	var outpost := ContentCatalog.outpost()
	state.spawn(hall, MatchState.Faction.PLAYER, Vector2i(2, 0))
	var enemy := state.spawn(outpost, MatchState.Faction.ENEMY, Vector2i(1, 7))
	if AutoCombat.evaluate_result(state) != "":
		push_error("MatchGoalTest: premature outpost win")
		return false
	enemy.alive = false
	var result := AutoCombat.evaluate_result(state)
	if not result.begins_with("胜利"):
		push_error("MatchGoalTest: expected outpost win, got %s" % result)
		return false
	print("MatchGoalTest: outpost_goal OK")
	return true


static func _test_wave_goal() -> bool:
	var state := MatchState.new()
	state.battle_goal = MatchState.BattleGoal.CLEAR_WAVES
	state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	if AutoCombat.evaluate_result(state) != "":
		push_error("MatchGoalTest: wave win before army spawned")
		return false
	state.spawned_wave_mask = AutoCombat.ARMY_SPAWNED_BIT
	var raider := state.spawn_at_pos(ContentCatalog.raider(), MatchState.Faction.ENEMY, Vector2(2.5, 6.5))
	if AutoCombat.evaluate_result(state) != "":
		push_error("MatchGoalTest: wave win while raiders live")
		return false
	raider.alive = false
	var result := AutoCombat.evaluate_result(state)
	if not result.begins_with("胜利"):
		push_error("MatchGoalTest: expected wave win, got %s" % result)
		return false
	print("MatchGoalTest: wave_goal OK")
	return true


static func _test_age_gates_tower() -> bool:
	var state := MatchState.new()
	state.age = MatchState.Age.DARK
	state.gold = 200
	state.wood = 200
	var tower := ContentCatalog.arrow_tower()
	if state.try_spend(tower):
		push_error("MatchGoalTest: tower spend allowed in dark age")
		return false
	if not state.try_age_up():
		push_error("MatchGoalTest: age up failed")
		return false
	if not state.try_spend(tower):
		push_error("MatchGoalTest: tower spend blocked after feudal")
		return false
	print("MatchGoalTest: age_gates_tower OK")
	return true
