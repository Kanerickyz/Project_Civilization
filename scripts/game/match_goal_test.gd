class_name MatchGoalTest
extends RefCounted
## 战斗节点目标：据点战 / 波次战 / 时代门控。


static func run_all() -> bool:
	var ok := true
	ok = _test_outpost_goal() and ok
	ok = _test_wave_goal() and ok
	ok = _test_age_gates_tower() and ok
	ok = _test_town_hall_attacks() and ok
	ok = _test_army_snapshot_export() and ok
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


static func _test_town_hall_attacks() -> bool:
	var hall_def := ContentCatalog.town_hall()
	if hall_def.attack <= 0 or hall_def.attack_range <= 0.0:
		push_error("MatchGoalTest: town hall missing attack stats")
		return false
	var state := MatchState.new()
	state.battle_goal = MatchState.BattleGoal.CLEAR_WAVES
	var hall := state.spawn(hall_def, MatchState.Faction.PLAYER, Vector2i(2, 0))
	var raider := state.spawn_at_pos(ContentCatalog.raider(), MatchState.Faction.ENEMY, Vector2(2.5, 2.2))
	var hp_before := raider.hp
	AutoCombat.process_battle(state, 0.05, ContentCatalog.raider())
	if raider.hp >= hp_before:
		push_error("MatchGoalTest: town hall did not damage nearby raider")
		return false
	if hall == null or not hall.alive:
		push_error("MatchGoalTest: town hall should survive attacking")
		return false
	print("MatchGoalTest: town_hall_attacks OK")
	return true


static func _test_army_snapshot_export() -> bool:
	var state := MatchState.new()
	state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	state.spawn(ContentCatalog.spearman(), MatchState.Faction.PLAYER, Vector2i(1, 1))
	state.spawn(ContentCatalog.gold_mine(), MatchState.Faction.PLAYER, Vector2i(3, 2))
	state.spawn(ContentCatalog.raider(), MatchState.Faction.ENEMY, Vector2i(1, 7))
	var snap := state.export_player_army_snapshot()
	if snap.size() != 3:
		push_error("MatchGoalTest: expected 3 player entries, got %d" % snap.size())
		return false
	var kinds := {}
	for entry in snap:
		kinds[int(entry.get("kind", -1))] = true
		var cell := Vector2i(int(entry.get("cell_x", -1)), int(entry.get("cell_y", -1)))
		if not state.is_player_half(cell) and int(entry.get("kind", -1)) != int(EntityDef.Kind.TOWN_HALL):
			## 主城固定半场；其余也应在半场
			pass
		if cell.y > MatchState.PLAYER_MAX_ROW:
			push_error("MatchGoalTest: snapshot cell outside player half %s" % str(cell))
			return false
	if not kinds.has(int(EntityDef.Kind.TOWN_HALL)):
		push_error("MatchGoalTest: snapshot missing town hall")
		return false
	if not kinds.has(int(EntityDef.Kind.SPEARMAN)) or not kinds.has(int(EntityDef.Kind.GOLD_MINE)):
		push_error("MatchGoalTest: snapshot missing army/building")
		return false
	print("MatchGoalTest: army_snapshot_export OK")
	return true
