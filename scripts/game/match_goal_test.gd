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
	ok = _test_economy_building_income() and ok
	ok = _test_units_do_not_occupy_cells() and ok
	ok = _test_enemy_army_size_reduced() and ok
	return ok


static func _test_units_do_not_occupy_cells() -> bool:
	var state := MatchState.new()
	state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	var spear := state.spawn(ContentCatalog.spearman(), MatchState.Faction.PLAYER, Vector2i(1, 1))
	if spear == null:
		push_error("MatchGoalTest: spearman spawn failed")
		return false
	if state.occupancy.has(Vector2i(1, 1)):
		push_error("MatchGoalTest: mobile unit must not claim cell occupancy")
		return false
	var mine := state.spawn(ContentCatalog.gold_mine(), MatchState.Faction.PLAYER, Vector2i(1, 1))
	if mine == null:
		push_error("MatchGoalTest: building should place on cell occupied only by unit presence")
		return false
	if int(state.occupancy[Vector2i(1, 1)]) != mine.id:
		push_error("MatchGoalTest: occupancy should point at building, not unit")
		return false
	state.snap_mobile_units_to_grid()
	if state.occupancy.has(Vector2i(1, 1)) and int(state.occupancy[Vector2i(1, 1)]) == spear.id:
		push_error("MatchGoalTest: snap must not let unit steal building cell")
		return false
	for cell in state.occupancy.keys():
		var ent := state.get_entity(int(state.occupancy[cell]))
		if ent != null and not MatchState.claims_cell(ent.def):
			push_error("MatchGoalTest: occupancy leaked a non-building id=%d" % ent.id)
			return false
	print("MatchGoalTest: units_do_not_occupy_cells OK")
	return true


static func _test_enemy_army_size_reduced() -> bool:
	if AutoCombat.OUTPOST_RAIDERS_PER_OUTPOST > 4:
		push_error(
			"MatchGoalTest: outpost raiders too high (%d)" % AutoCombat.OUTPOST_RAIDERS_PER_OUTPOST
		)
		return false
	if AutoCombat.WAVE_ARMY_COUNT > 8:
		push_error("MatchGoalTest: wave army too high (%d)" % AutoCombat.WAVE_ARMY_COUNT)
		return false
	var state := MatchState.new()
	state.battle_goal = MatchState.BattleGoal.OUTPOSTS
	state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	state.spawn(ContentCatalog.outpost(), MatchState.Faction.ENEMY, Vector2i(1, 7))
	state.spawn(ContentCatalog.outpost(), MatchState.Faction.ENEMY, Vector2i(3, 7))
	AutoCombat.spawn_enemy_army(state, ContentCatalog.raider())
	var raiders := state.count_living_raiders()
	var expect := AutoCombat.OUTPOST_RAIDERS_PER_OUTPOST * 2
	if raiders != expect:
		push_error("MatchGoalTest: expected %d raiders got %d" % [expect, raiders])
		return false
	print("MatchGoalTest: enemy_army_size_reduced OK (%d)" % raiders)
	return true


static func _test_economy_building_income() -> bool:
	var state := MatchState.new()
	state.gold = 100
	state.wood = 40
	state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	state.spawn(ContentCatalog.farm(), MatchState.Faction.PLAYER, Vector2i(0, 0))
	state.spawn(ContentCatalog.mill(), MatchState.Faction.PLAYER, Vector2i(1, 0))
	state.spawn(ContentCatalog.lumber_camp(), MatchState.Faction.PLAYER, Vector2i(0, 1))
	state.spawn(ContentCatalog.gold_mine(), MatchState.Faction.PLAYER, Vector2i(1, 1))
	state.spawn(ContentCatalog.house(), MatchState.Faction.PLAYER, Vector2i(3, 0))
	state.spawn(ContentCatalog.market(), MatchState.Faction.PLAYER, Vector2i(4, 0))
	## 农田5 + 磨坊8 + 采矿12 + 市场6 = 31 金；伐木10 + 采矿石stub5 = 15 木；房屋不产资源。
	var expect_gold := MatchState.BASE_GOLD_INCOME + 5 + 8 + 12 + 6
	var expect_wood := MatchState.BASE_WOOD_INCOME + 10 + 5
	state.apply_economy_income()
	if state.last_income_gold != expect_gold or state.gold != 100 + expect_gold:
		push_error(
			"MatchGoalTest: gold income want %d got last=%d gold=%d"
			% [expect_gold, state.last_income_gold, state.gold]
		)
		return false
	if state.last_income_wood != expect_wood or state.wood != 40 + expect_wood:
		push_error(
			"MatchGoalTest: wood income want %d got last=%d wood=%d"
			% [expect_wood, state.last_income_wood, state.wood]
		)
		return false
	if state.population_cap() < MatchState.POPULATION_CAP + 2:
		push_error("MatchGoalTest: house should raise population cap")
		return false
	if state.last_income_note.is_empty():
		push_error("MatchGoalTest: missing income note")
		return false
	print("MatchGoalTest: economy_building_income OK")
	return true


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
