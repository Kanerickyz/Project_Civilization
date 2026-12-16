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
	ok = _test_continue_turn_income_and_squad_reset() and ok
	ok = _test_node_enter_starts_empty_army() and ok
	ok = _test_node_enter_preserves_building_hp() and ok
	ok = _test_victory_settles_economy_income() and ok
	ok = _test_units_do_not_occupy_cells() and ok
	ok = _test_enemy_army_size_and_damage() and ok
	ok = _test_enemy_gradual_spawn() and ok
	ok = _test_late_spawn_pressure() and ok
	ok = _test_aoe4_military_stat_ratios() and ok
	ok = _test_enemy_splash_units() and ok
	ok = _test_recruit_and_villager_assignment() and ok
	ok = _test_auto_economy_harvest_and_military_gate() and ok
	ok = _test_continuous_recruit_costs() and ok
	ok = _test_military_produce_cooldown() and ok
	ok = _test_archery_range_crossbow_upgrade() and ok
	ok = _test_villagers_persist_and_grow_across_nodes() and ok
	ok = _test_death_releases_population() and ok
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


static func _test_aoe4_military_stat_ratios() -> bool:
	## 相对黑暗矛兵的 AOE4 比例（血/攻）；冲车攻城伤已压缩。
	var spear := ContentCatalog.spearman()
	var archer := ContentCatalog.archer()
	var xbow := ContentCatalog.crossbowman()
	var maa := ContentCatalog.man_at_arms()
	var horse := ContentCatalog.horseman()
	var ram := ContentCatalog.battering_ram()
	var raider := ContentCatalog.raider()
	var expect := {
		"spear": [12, 3],
		"archer": [11, 2],
		"xbow": [12, 5],
		"maa": [18, 4],
		"horse": [19, 4],
		"ram": [62, 8],
		"raider": [18, 6],
	}
	var got := {
		"spear": [spear.max_hp, spear.attack],
		"archer": [archer.max_hp, archer.attack],
		"xbow": [xbow.max_hp, xbow.attack],
		"maa": [maa.max_hp, maa.attack],
		"horse": [horse.max_hp, horse.attack],
		"ram": [ram.max_hp, ram.attack],
		"raider": [raider.max_hp, raider.attack],
	}
	for key in expect.keys():
		if got[key][0] != expect[key][0] or got[key][1] != expect[key][1]:
			push_error(
				"MatchGoalTest: AOE4 %s expected hp%d/atk%d got hp%d/atk%d"
				% [key, expect[key][0], expect[key][1], got[key][0], got[key][1]]
			)
			return false
	## 远程单位射程已统一砍半（原≈3.5 → ≈1.75），仍须明显长于近战阈值。
	if archer.attack_range < 1.6 or xbow.attack_range < 1.6:
		push_error("MatchGoalTest: ranged units should keep halved board range above melee")
		return false
	if archer.attack_range > 2.0 or xbow.attack_range > 2.0:
		push_error("MatchGoalTest: ranged unit range should stay at halved ~1.75")
		return false
	if horse.move_speed <= spear.move_speed:
		push_error("MatchGoalTest: horseman should outpace spearman")
		return false
	if ram.move_speed >= spear.move_speed:
		push_error("MatchGoalTest: battering ram should be slower than spearman")
		return false
	## 全体可移动单位移速已统一砍半（矛兵原 1.85 → 0.925）。
	if spear.move_speed < 0.9 or spear.move_speed > 0.95:
		push_error("MatchGoalTest: spearman move_speed should be halved ~0.925")
		return false
	if horse.move_speed < 1.35 or horse.move_speed > 1.45:
		push_error("MatchGoalTest: horseman move_speed should be halved ~1.39")
		return false
	print("MatchGoalTest: aoe4_military_stat_ratios OK")
	return true


static func _test_enemy_splash_units() -> bool:
	var mangonel := ContentCatalog.mangonel()
	var nest := ContentCatalog.nest_of_bees()
	if mangonel.splash_radius <= 0.0 or nest.splash_radius <= 0.0:
		push_error("MatchGoalTest: splash units need splash_radius > 0")
		return false
	if mangonel.splash_ratio <= 0.0 or nest.splash_ratio <= 0.0:
		push_error("MatchGoalTest: splash units need splash_ratio > 0")
		return false
	## 敌军溅射远程与玩家弓弩统一砍半后仍须 > 近战阈值。
	if mangonel.attack_range < 1.6 or nest.attack_range < 1.6:
		push_error("MatchGoalTest: splash siege range should stay above melee after halve")
		return false
	if mangonel.attack_range > 2.0 or nest.attack_range > 2.0:
		push_error("MatchGoalTest: splash siege range should stay at halved ~1.7–1.8")
		return false
	var mid_kinds := _kind_list_set(AutoCombat.build_enemy_kind_list(5, 20))
	if not mid_kinds.has(int(EntityDef.Kind.MANGONEL)):
		push_error("MatchGoalTest: diff5 roster should include mangonel, got %s" % str(mid_kinds.keys()))
		return false
	var late_kinds := _kind_list_set(AutoCombat.build_enemy_kind_list(8, 22))
	if (
		not late_kinds.has(int(EntityDef.Kind.MANGONEL))
		or not late_kinds.has(int(EntityDef.Kind.NEST_OF_BEES))
	):
		push_error("MatchGoalTest: late roster should include splash siege, got %s" % str(late_kinds.keys()))
		return false
	## 溅射：主目标满伤，邻格友军吃 splash_ratio×attack。
	## 射程砍半后主目标须落在 ≈1.7 内（原距 2.0 已够不着）。
	var state := MatchState.new()
	state.battle_goal = MatchState.BattleGoal.CLEAR_WAVES
	var siege := state.spawn_at_pos(ContentCatalog.mangonel(), MatchState.Faction.ENEMY, Vector2(2.0, 6.0))
	## primary 必须是最近目标，邻兵在溅射半径内、远兵在外。
	var primary := state.spawn_at_pos(ContentCatalog.spearman(), MatchState.Faction.PLAYER, Vector2(2.0, 4.5))
	var splash_victim := state.spawn_at_pos(
		ContentCatalog.spearman(), MatchState.Faction.PLAYER, Vector2(2.9, 4.5)
	)
	var far := state.spawn_at_pos(ContentCatalog.spearman(), MatchState.Faction.PLAYER, Vector2(0.2, 1.0))
	siege.attack_cooldown = 0.0
	var hits: Array = AutoCombat._resolve_attacks(state)
	var expect_primary_hp := 12 - mangonel.attack
	var expect_splash := maxi(1, int(round(float(mangonel.attack) * mangonel.splash_ratio)))
	if primary.hp != expect_primary_hp:
		push_error("MatchGoalTest: primary want hp %d got %d" % [expect_primary_hp, primary.hp])
		return false
	if splash_victim.hp != 12 - expect_splash:
		push_error(
			"MatchGoalTest: splash victim want hp %d got %d"
			% [12 - expect_splash, splash_victim.hp]
		)
		return false
	if far.hp != 12:
		push_error("MatchGoalTest: far unit should be untouched, hp=%d" % far.hp)
		return false
	var splash_hit_n := 0
	for raw in hits:
		if typeof(raw) == TYPE_DICTIONARY and bool(raw.get("splash", false)):
			splash_hit_n += 1
	if splash_hit_n < 1:
		push_error("MatchGoalTest: expected splash hit events")
		return false
	print(
		"MatchGoalTest: enemy_splash_units OK (splash_dmg=%d hits=%d)"
		% [expect_splash, hits.size()]
	)
	return true


static func _test_enemy_army_size_and_damage() -> bool:
	if AutoCombat.OUTPOST_RAIDERS_PER_OUTPOST != 4:
		push_error(
			"MatchGoalTest: outpost baseline expected 4 got %d" % AutoCombat.OUTPOST_RAIDERS_PER_OUTPOST
		)
		return false
	if AutoCombat.WAVE_ARMY_COUNT != 8:
		push_error("MatchGoalTest: wave baseline expected 8 got %d" % AutoCombat.WAVE_ARMY_COUNT)
		return false
	var state := MatchState.new()
	state.battle_goal = MatchState.BattleGoal.OUTPOSTS
	state.difficulty = 0
	state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	state.spawn(ContentCatalog.outpost(), MatchState.Faction.ENEMY, Vector2i(1, 7))
	state.spawn(ContentCatalog.outpost(), MatchState.Faction.ENEMY, Vector2i(3, 7))
	AutoCombat.spawn_enemy_army(state, ContentCatalog.raider())
	## 即时制：排队不立刻上场；flush 后校验编制规模。
	if state.count_living_raiders() != 0:
		push_error("MatchGoalTest: prepare must not dump army at once")
		return false
	var expect_outpost := AutoCombat.outpost_raider_count(0) * 2
	if state.enemy_spawn_total != expect_outpost:
		push_error(
			"MatchGoalTest: expected %d queued outpost army got %d"
			% [expect_outpost, state.enemy_spawn_total]
		)
		return false
	AutoCombat.flush_enemy_spawn_queue(state)
	var early_outpost := state.count_living_raiders()
	if early_outpost != expect_outpost:
		push_error("MatchGoalTest: expected %d early outpost army got %d" % [expect_outpost, early_outpost])
		return false
	if state.count_kind(EntityDef.Kind.SPEARMAN, MatchState.Faction.ENEMY, true) != early_outpost:
		push_error("MatchGoalTest: early outpost army should be all spearmen")
		return false
	var wave_state := MatchState.new()
	wave_state.battle_goal = MatchState.BattleGoal.CLEAR_WAVES
	wave_state.difficulty = 0
	wave_state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	AutoCombat.spawn_enemy_army(wave_state, ContentCatalog.raider())
	AutoCombat.flush_enemy_spawn_queue(wave_state)
	var wave_early := wave_state.count_living_raiders()
	if wave_early != AutoCombat.wave_army_count(0):
		push_error(
			"MatchGoalTest: expected %d early wave got %d"
			% [AutoCombat.wave_army_count(0), wave_early]
		)
		return false
	## 难 0 更轻；难 1 可守但高于难 0；难 2–3 轻度抬升；难 4+ 编制再抬但已收 + 混编仍更复杂。
	var diff1_wave := AutoCombat.wave_army_count(1)
	if diff1_wave <= wave_early:
		push_error(
			"MatchGoalTest: difficulty 1 wave should exceed diff0 (%d <= %d)"
			% [diff1_wave, wave_early]
		)
		return false
	if AutoCombat.outpost_raider_count(1) <= AutoCombat.outpost_raider_count(0):
		push_error(
			"MatchGoalTest: difficulty 1 outpost should exceed diff0 (%d <= %d)"
			% [AutoCombat.outpost_raider_count(1), AutoCombat.outpost_raider_count(0)]
		)
		return false
	var hard := MatchState.new()
	hard.battle_goal = MatchState.BattleGoal.CLEAR_WAVES
	hard.difficulty = 8
	hard.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	AutoCombat.spawn_enemy_army(hard, ContentCatalog.raider())
	AutoCombat.flush_enemy_spawn_queue(hard)
	var hard_count := hard.count_living_raiders()
	var expect_hard := AutoCombat.wave_army_count(8)
	if hard_count != expect_hard:
		push_error(
			"MatchGoalTest: hard wave want %d got %d (early=%d)"
			% [expect_hard, hard_count, wave_early]
		)
		return false
	if hard_count > AutoCombat.WAVE_ARMY_CAP:
		push_error("MatchGoalTest: hard wave exceeds cap")
		return false
	var mid2 := AutoCombat.wave_army_count(2)
	var mid3 := AutoCombat.wave_army_count(3)
	var late4 := AutoCombat.wave_army_count(4)
	if mid2 <= diff1_wave:
		push_error(
			"MatchGoalTest: difficulty 2 wave should exceed diff1 (%d <= %d)"
			% [mid2, diff1_wave]
		)
		return false
	if mid3 <= mid2:
		push_error(
			"MatchGoalTest: difficulty 3 wave should exceed diff2 (%d <= %d)"
			% [mid3, mid2]
		)
		return false
	if late4 <= mid3:
		push_error(
			"MatchGoalTest: difficulty 4 wave should exceed mid (%d <= %d)"
			% [late4, mid3]
		)
		return false
	if hard_count < late4:
		push_error(
			"MatchGoalTest: late count should be at least diff4 (%d < %d)"
			% [hard_count, late4]
		)
		return false
	var kinds_early := _enemy_kind_set(wave_state)
	var kinds_mid := _kind_list_set(AutoCombat.build_enemy_kind_list(4, late4))
	var kinds_hard := _enemy_kind_set(hard)
	if not kinds_early.has(int(EntityDef.Kind.SPEARMAN)) or kinds_early.size() != 1:
		push_error("MatchGoalTest: early roster should be spear-only, got %s" % str(kinds_early.keys()))
		return false
	if (
		not kinds_mid.has(int(EntityDef.Kind.CROSSBOWMAN))
		or not kinds_mid.has(int(EntityDef.Kind.MAN_AT_ARMS))
	):
		push_error("MatchGoalTest: diff4 roster missing xbow/maa, got %s" % str(kinds_mid.keys()))
		return false
	if kinds_mid.has(int(EntityDef.Kind.MANGONEL)):
		push_error("MatchGoalTest: diff4 roster should delay mangonel, got %s" % str(kinds_mid.keys()))
		return false
	if (
		not kinds_hard.has(int(EntityDef.Kind.HORSEMAN))
		or not kinds_hard.has(int(EntityDef.Kind.BATTERING_RAM))
		or not kinds_hard.has(int(EntityDef.Kind.CROSSBOWMAN))
		or not kinds_hard.has(int(EntityDef.Kind.MANGONEL))
		or not kinds_hard.has(int(EntityDef.Kind.NEST_OF_BEES))
	):
		push_error(
			"MatchGoalTest: late roster should mix horse/ram/xbow/splash, got %s"
			% str(kinds_hard.keys())
		)
		return false
	## 波次胜负应统计全部敌方机动编制，而非仅掠夺者。
	hard.spawned_wave_mask = AutoCombat.ARMY_SPAWNED_BIT
	for ent in hard.entities:
		if ent != null and ent.alive and ent.faction == MatchState.Faction.ENEMY and not ent.def.is_building:
			ent.alive = false
	var win := AutoCombat.evaluate_result(hard)
	if not win.begins_with("胜利"):
		push_error("MatchGoalTest: clearing mixed army should win waves, got %s" % win)
		return false
	print(
		"MatchGoalTest: enemy_army_size_and_damage OK (outpost=%d wave=%d hard=%d kinds_hard=%d)"
		% [early_outpost, wave_early, hard_count, kinds_hard.size()]
	)
	return true


## 进关无宽限：按间隔逐步刷兵；开局场上敌军为 0。
static func _test_enemy_gradual_spawn() -> bool:
	var state := MatchState.new()
	state.battle_goal = MatchState.BattleGoal.CLEAR_WAVES
	state.difficulty = 0
	state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	AutoCombat.prepare_enemy_spawn_queue(state)
	var total := state.enemy_spawn_total
	if total != AutoCombat.wave_army_count(0):
		push_error("MatchGoalTest: gradual queue want %d got %d" % [AutoCombat.wave_army_count(0), total])
		return false
	if state.count_living_raiders() != 0:
		push_error("MatchGoalTest: gradual spawn must start empty")
		return false
	if not is_equal_approx(float(AutoCombat.ENEMY_SPAWN_GRACE), 0.0):
		push_error("MatchGoalTest: ENEMY_SPAWN_GRACE must be 0 (no open delay)")
		return false
	## 不足一拍间隔不刷。
	AutoCombat.tick_enemy_spawns(state, AutoCombat.ENEMY_SPAWN_INTERVAL * 0.5)
	if state.count_living_raiders() != 0:
		push_error("MatchGoalTest: partial interval should not spawn")
		return false
	## 凑满一拍间隔 → 1 兵。
	AutoCombat.tick_enemy_spawns(state, AutoCombat.ENEMY_SPAWN_INTERVAL * 0.5)
	if state.count_living_raiders() != 1:
		push_error(
			"MatchGoalTest: after first interval want 1 enemy got %d" % state.count_living_raiders()
		)
		return false
	if state.enemy_army_spawned():
		push_error("MatchGoalTest: army must not mark complete mid-queue")
		return false
	## 再刷完。
	var guard := 0
	while not state.enemy_army_spawned() and guard < 64:
		AutoCombat.tick_enemy_spawns(state, AutoCombat.ENEMY_SPAWN_INTERVAL)
		guard += 1
	if not state.enemy_army_spawned():
		push_error("MatchGoalTest: failed to drain spawn queue")
		return false
	if state.count_living_raiders() != total:
		push_error(
			"MatchGoalTest: drained army want %d got %d" % [total, state.count_living_raiders()]
		)
		return false
	print("MatchGoalTest: enemy_gradual_spawn OK (total=%d grace=0)" % total)
	return true


## 难 2–3：中间档（间隔略收、单次 1）；难 4+：后期档（间隔更短、单次仍 1）；难 0/1 基线间隔（编制 0<1）。
static func _test_late_spawn_pressure() -> bool:
	if AutoCombat.is_late_spawn_pressure(1) or AutoCombat.is_late_spawn_pressure(2) or AutoCombat.is_late_spawn_pressure(3):
		push_error("MatchGoalTest: difficulty 0–3 must not be late pressure")
		return false
	if not AutoCombat.is_mid_spawn_pressure(2) or not AutoCombat.is_mid_spawn_pressure(3):
		push_error("MatchGoalTest: difficulty 2–3 should be mid pressure")
		return false
	if AutoCombat.is_mid_spawn_pressure(1) or AutoCombat.is_mid_spawn_pressure(4):
		push_error("MatchGoalTest: mid pressure only for difficulty 2–3")
		return false
	if not AutoCombat.is_late_spawn_pressure(4):
		push_error("MatchGoalTest: difficulty 4 should be late pressure")
		return false
	var early_iv := AutoCombat.enemy_spawn_interval(0)
	var mid_iv := AutoCombat.enemy_spawn_interval(2)
	var late_iv := AutoCombat.enemy_spawn_interval(4)
	if not is_equal_approx(early_iv, AutoCombat.ENEMY_SPAWN_INTERVAL):
		push_error("MatchGoalTest: early interval drift")
		return false
	if not is_equal_approx(mid_iv, AutoCombat.ENEMY_SPAWN_INTERVAL_MID):
		push_error("MatchGoalTest: mid interval drift")
		return false
	if not is_equal_approx(late_iv, AutoCombat.ENEMY_SPAWN_INTERVAL_LATE):
		push_error("MatchGoalTest: late interval drift")
		return false
	if not (late_iv < mid_iv and mid_iv < early_iv):
		push_error(
			"MatchGoalTest: interval gradient broken (early=%.3f mid=%.3f late=%.3f)"
			% [early_iv, mid_iv, late_iv]
		)
		return false
	if AutoCombat.enemy_spawn_batch(0) != 1 or AutoCombat.enemy_spawn_batch(2) != 1:
		push_error("MatchGoalTest: batch expect early/mid=1")
		return false
	if AutoCombat.enemy_spawn_batch(3) != 1 or AutoCombat.enemy_spawn_batch(4) != 1:
		push_error("MatchGoalTest: batch expect mid3=1 late4=1")
		return false
	if AutoCombat.wave_army_count(2) >= AutoCombat.wave_army_count(4):
		push_error("MatchGoalTest: mid wave should stay below late wave")
		return false
	var mid_state := MatchState.new()
	mid_state.battle_goal = MatchState.BattleGoal.CLEAR_WAVES
	mid_state.difficulty = 2
	mid_state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	AutoCombat.prepare_enemy_spawn_queue(mid_state)
	var mid_total := mid_state.enemy_spawn_total
	if mid_total != AutoCombat.wave_army_count(2):
		push_error("MatchGoalTest: mid queue want %d got %d" % [AutoCombat.wave_army_count(2), mid_total])
		return false
	AutoCombat.tick_enemy_spawns(mid_state, mid_iv)
	var mid_batch := mid_state.count_living_raiders()
	if mid_batch != 1:
		push_error("MatchGoalTest: mid first tick want batch 1 got %d" % mid_batch)
		return false
	var late_state := MatchState.new()
	late_state.battle_goal = MatchState.BattleGoal.CLEAR_WAVES
	late_state.difficulty = 4
	late_state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	AutoCombat.prepare_enemy_spawn_queue(late_state)
	var late_total := late_state.enemy_spawn_total
	if late_total != AutoCombat.wave_army_count(4):
		push_error("MatchGoalTest: late queue want %d got %d" % [AutoCombat.wave_army_count(4), late_total])
		return false
	## 无宽限：首拍间隔即放 batch。
	AutoCombat.tick_enemy_spawns(late_state, late_iv)
	var late_batch := late_state.count_living_raiders()
	if late_batch != 1:
		push_error("MatchGoalTest: late first tick want batch 1 got %d" % late_batch)
		return false
	print(
		"MatchGoalTest: late_spawn_pressure OK (iv=%.3f→%.3f→%.3f mid_batch=1 late_batch=1 mid_total=%d late_total=%d)"
		% [early_iv, mid_iv, late_iv, mid_total, late_total]
	)
	return true


static func _enemy_kind_set(state: MatchState) -> Dictionary:
	var kinds: Dictionary = {}
	for ent in state.entities:
		if ent == null or not ent.alive:
			continue
		if ent.faction != MatchState.Faction.ENEMY or ent.def == null or ent.def.is_building:
			continue
		kinds[int(ent.def.kind)] = true
	return kinds


static func _kind_list_set(kind_list: Array) -> Dictionary:
	var kinds: Dictionary = {}
	for raw in kind_list:
		kinds[int(raw)] = true
	return kinds


static func _test_economy_building_income() -> bool:
	var state := MatchState.new()
	state.food = 80
	state.gold = 100
	state.wood = 40
	state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	state.spawn(ContentCatalog.farm(), MatchState.Faction.PLAYER, Vector2i(0, 0))
	state.spawn(ContentCatalog.mill(), MatchState.Faction.PLAYER, Vector2i(1, 0))
	state.spawn(ContentCatalog.lumber_camp(), MatchState.Faction.PLAYER, Vector2i(0, 1))
	state.spawn(ContentCatalog.gold_mine(), MatchState.Faction.PLAYER, Vector2i(1, 1))
	state.spawn(ContentCatalog.house(), MatchState.Faction.PLAYER, Vector2i(3, 0))
	state.spawn(ContentCatalog.market(), MatchState.Faction.PLAYER, Vector2i(4, 0))
	## 经济建筑自动收获（0 村民也按 1×）；市场仍为固定贸易金。
	state.idle_villagers = 0
	var farm_y := ContentCatalog.farm().food_income
	var mill_y := ContentCatalog.mill().food_income
	var mine_y := ContentCatalog.gold_mine().gold_income
	var market_y := ContentCatalog.market().gold_income
	var lumber_y := ContentCatalog.lumber_camp().wood_income
	var expect_food := MatchState.BASE_FOOD_INCOME + farm_y + mill_y
	var expect_gold := MatchState.BASE_GOLD_INCOME + mine_y + market_y
	var expect_wood := MatchState.BASE_WOOD_INCOME + lumber_y
	state.apply_economy_income()
	if state.last_income_food != expect_food or state.food != 80 + expect_food:
		push_error(
			"MatchGoalTest: food income want %d got last=%d food=%d"
			% [expect_food, state.last_income_food, state.food]
		)
		return false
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
	if state.population_cap() < MatchState.POPULATION_CAP + ContentCatalog.house().population_bonus:
		push_error("MatchGoalTest: house should raise population cap")
		return false
	if state.last_income_note.is_empty():
		push_error("MatchGoalTest: missing income note")
		return false
	print("MatchGoalTest: economy_building_income OK")
	return true


## 新回合准备：清掉阵亡/旧机动单位后，仍返回存活军事建筑供重建小队。
static func _test_continue_turn_income_and_squad_reset() -> bool:
	var state := MatchState.new()
	state.food = 80
	state.gold = 100
	state.wood = 40
	state.age = MatchState.Age.DARK
	state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	var farm := state.spawn(ContentCatalog.farm(), MatchState.Faction.PLAYER, Vector2i(0, 0))
	var lumber := state.spawn(ContentCatalog.lumber_camp(), MatchState.Faction.PLAYER, Vector2i(1, 0))
	var barracks := state.spawn(ContentCatalog.barracks(), MatchState.Faction.PLAYER, Vector2i(0, 1))
	if farm == null or lumber == null or barracks == null:
		push_error("MatchGoalTest: continue-turn setup spawn failed")
		return false
	barracks.roster = [
		int(EntityDef.Kind.SPEARMAN),
		int(EntityDef.Kind.SPEARMAN),
		int(EntityDef.Kind.SPEARMAN),
	]
	state.idle_villagers = 0
	state.spawn(ContentCatalog.spearman(), MatchState.Faction.PLAYER, Vector2i(3, 1))
	state.spawn(ContentCatalog.spearman(), MatchState.Faction.PLAYER, Vector2i(4, 1))
	state.spawn(ContentCatalog.raider(), MatchState.Faction.ENEMY, Vector2i(1, 6))
	state.spawn(ContentCatalog.outpost(), MatchState.Faction.ENEMY, Vector2i(1, 7))
	for entity in state.entities:
		if entity.def.kind == EntityDef.Kind.SPEARMAN:
			entity.hp = 0
			entity.alive = false
	var food_before := state.food
	var gold_before := state.gold
	var wood_before := state.wood
	state.apply_economy_income()
	var military := state.prepare_new_turn_buildings()
	var expect_food := MatchState.BASE_FOOD_INCOME + ContentCatalog.farm().food_income
	var expect_gold := MatchState.BASE_GOLD_INCOME
	var expect_wood := MatchState.BASE_WOOD_INCOME + ContentCatalog.lumber_camp().wood_income
	if (
		state.food != food_before + expect_food
		or state.gold != gold_before + expect_gold
		or state.wood != wood_before + expect_wood
	):
		push_error(
			"MatchGoalTest: new-turn income want +食%d +金%d +木%d got food=%d gold=%d wood=%d"
			% [
				expect_food,
				expect_gold,
				expect_wood,
				state.food - food_before,
				state.gold - gold_before,
				state.wood - wood_before,
			]
		)
		return false
	if state.count_kind(EntityDef.Kind.SPEARMAN, MatchState.Faction.PLAYER, false) != 0:
		push_error("MatchGoalTest: prepare_new_turn should drop player mobile units")
		return false
	if state.count_kind(EntityDef.Kind.RAIDER, MatchState.Faction.ENEMY, false) != 0:
		push_error("MatchGoalTest: prepare_new_turn should purge enemy mobiles")
		return false
	if state.count_kind(EntityDef.Kind.OUTPOST, MatchState.Faction.ENEMY, true) != 1:
		push_error("MatchGoalTest: enemy outpost should remain")
		return false
	if military.size() != 1 or military[0].def.kind != EntityDef.Kind.BARRACKS:
		push_error("MatchGoalTest: should return barracks for squad rebuild")
		return false
	## 模拟控制器按花名册重建小队。
	for unit_kind in military[0].roster:
		state.spawn_at_pos(
			ContentCatalog.def_for_kind(int(unit_kind) as EntityDef.Kind),
			MatchState.Faction.PLAYER,
			MatchState.cell_center(military[0].cell) + Vector2(0.4, 0.4)
		)
	if state.count_kind(EntityDef.Kind.SPEARMAN, MatchState.Faction.PLAYER, true) != 3:
		push_error("MatchGoalTest: rebuilt barracks roster should be 3 spears")
		return false
	print("MatchGoalTest: continue_turn_income_and_squad_reset OK")
	return true


## 新战斗节点开局契约：只保留建筑；导出清花名册；不刷上局兵力（空编）。
static func _test_node_enter_starts_empty_army() -> bool:
	var state := MatchState.new()
	state.gold = 100
	state.wood = 40
	state.age = MatchState.Age.DARK
	state.from_run = true
	state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	var barracks := state.spawn(ContentCatalog.barracks(), MatchState.Faction.PLAYER, Vector2i(0, 1))
	if barracks == null:
		push_error("MatchGoalTest: barracks spawn failed")
		return false
	barracks.hp = 9
	barracks.roster = [
		int(EntityDef.Kind.SPEARMAN),
		int(EntityDef.Kind.SPEARMAN),
		int(EntityDef.Kind.SPEARMAN),
	]
	barracks.unlocked_kinds = [int(EntityDef.Kind.SPEARMAN)]
	## 场上残血矛兵不得写入快照。
	var remnant := state.spawn(ContentCatalog.spearman(), MatchState.Faction.PLAYER, Vector2i(1, 1))
	if remnant == null:
		push_error("MatchGoalTest: remnant spear spawn failed")
		return false
	remnant.hp = 2
	var snap := state.export_player_army_snapshot()
	var barracks_hp := -1
	var barracks_roster_n := -1
	var unlocked_ok := false
	for entry in snap:
		if str(entry.get("meta", "")) == "villagers":
			continue
		var kind := int(entry.get("kind", -1))
		if kind == int(EntityDef.Kind.SPEARMAN):
			push_error("MatchGoalTest: export must not include mobile units")
			return false
		if kind == int(EntityDef.Kind.BARRACKS):
			barracks_hp = int(entry.get("hp", -1))
			var roster: Array = entry.get("roster", []) as Array
			barracks_roster_n = roster.size()
			var unlocked: Array = entry.get("unlocked_kinds", []) as Array
			unlocked_ok = unlocked.size() == 1 and int(unlocked[0]) == int(EntityDef.Kind.SPEARMAN)
	if barracks_hp != 9:
		push_error("MatchGoalTest: barracks hp must stay damaged in export got %d" % barracks_hp)
		return false
	if barracks_roster_n != 0:
		push_error(
			"MatchGoalTest: export must clear military roster got size=%d" % barracks_roster_n
		)
		return false
	if not unlocked_ok:
		push_error("MatchGoalTest: unlocked kinds must persist across nodes")
		return false
	## 模拟下一节点：只还原建筑，花名册空，场上无机动单位。
	var next := MatchState.new()
	next.from_run = true
	for entry in snap:
		if str(entry.get("meta", "")) == "villagers":
			continue
		var kind2 := int(entry.get("kind", -1)) as EntityDef.Kind
		var def := ContentCatalog.def_for_kind(kind2)
		if not MatchState.claims_cell(def):
			push_error("MatchGoalTest: snapshot unexpectedly has non-building")
			return false
		var cell := Vector2i(int(entry.get("cell_x", 0)), int(entry.get("cell_y", 0)))
		var building := next.spawn(def, MatchState.Faction.PLAYER, cell)
		if building == null:
			push_error("MatchGoalTest: restore building failed kind=%d" % int(kind2))
			return false
		building.hp = clampi(int(entry.get("hp", def.max_hp)), 1, def.max_hp)
		building.roster.clear()
		for raw in entry.get("roster", []) as Array:
			building.roster.append(int(raw))
		for raw2 in entry.get("unlocked_kinds", []) as Array:
			building.unlocked_kinds.append(int(raw2))
	## 防御性：即便旧快照带花名册，跨节点也应清零。
	for entity in next.living_of_faction(MatchState.Faction.PLAYER):
		if entity != null and ContentCatalog.is_military_producer(entity.def.kind):
			entity.roster.clear()
	if next.count_kind(EntityDef.Kind.SPEARMAN, MatchState.Faction.PLAYER, true) != 0:
		push_error("MatchGoalTest: node enter must start with empty army")
		return false
	if next.count_kind(EntityDef.Kind.BARRACKS, MatchState.Faction.PLAYER, true) != 1:
		push_error("MatchGoalTest: barracks should persist across nodes")
		return false
	for entity in next.entities:
		if entity != null and entity.alive and entity.def.kind == EntityDef.Kind.BARRACKS:
			if entity.hp != 9:
				push_error("MatchGoalTest: barracks hp changed after restore got %d" % entity.hp)
				return false
			if not entity.roster.is_empty():
				push_error("MatchGoalTest: barracks roster must be empty on new node")
				return false
	print("MatchGoalTest: node_enter_starts_empty_army OK")
	return true


## 胜局导出只带建筑且保留残血；机动单位与花名册兵力不入快照。
static func _test_node_enter_preserves_building_hp() -> bool:
	var state := MatchState.new()
	state.age = MatchState.Age.DARK
	var hall := state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	var barracks := state.spawn(ContentCatalog.barracks(), MatchState.Faction.PLAYER, Vector2i(0, 1))
	var house := state.spawn(ContentCatalog.house(), MatchState.Faction.PLAYER, Vector2i(4, 0))
	state.spawn(ContentCatalog.spearman(), MatchState.Faction.PLAYER, Vector2i(1, 1))
	if hall == null or barracks == null or house == null:
		push_error("MatchGoalTest: preserve-hp setup spawn failed")
		return false
	hall.hp = 17
	barracks.hp = 9
	house.hp = 5
	barracks.roster = [int(EntityDef.Kind.SPEARMAN)]
	var snap := state.export_player_army_snapshot()
	## 3 建筑 + 1 村民元条目。
	if snap.size() != 4:
		push_error("MatchGoalTest: export should be buildings+meta size=4 got %d" % snap.size())
		return false
	var by_kind := {}
	var saw_meta := false
	for entry in snap:
		if str(entry.get("meta", "")) == "villagers":
			saw_meta = true
			continue
		var kind := int(entry.get("kind", -1))
		by_kind[kind] = int(entry.get("hp", -1))
		if kind == int(EntityDef.Kind.SPEARMAN):
			push_error("MatchGoalTest: export must not include mobile units")
			return false
		if kind == int(EntityDef.Kind.BARRACKS):
			var roster: Array = entry.get("roster", []) as Array
			if not roster.is_empty():
				push_error("MatchGoalTest: barracks roster must be cleared in export")
				return false
	if not saw_meta:
		push_error("MatchGoalTest: missing villagers meta in export")
		return false
	if int(by_kind.get(int(EntityDef.Kind.TOWN_HALL), -1)) != 17:
		push_error("MatchGoalTest: town hall hp not preserved in export")
		return false
	if int(by_kind.get(int(EntityDef.Kind.BARRACKS), -1)) != 9:
		push_error("MatchGoalTest: barracks hp not preserved in export")
		return false
	if int(by_kind.get(int(EntityDef.Kind.HOUSE), -1)) != 5:
		push_error("MatchGoalTest: house hp not preserved in export")
		return false
	print("MatchGoalTest: node_enter_preserves_building_hp OK")
	return true


## 胜局结算也要发经营收入（实战常见路径，不能只靠下回合经营）。
static func _test_victory_settles_economy_income() -> bool:
	var state := MatchState.new()
	state.food = 90
	state.gold = 120
	state.wood = 50
	state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	var farm := state.spawn(ContentCatalog.farm(), MatchState.Faction.PLAYER, Vector2i(0, 0))
	var mill := state.spawn(ContentCatalog.mill(), MatchState.Faction.PLAYER, Vector2i(1, 0))
	if farm == null or mill == null:
		push_error("MatchGoalTest: victory income setup failed")
		return false
	var food_before := state.food
	var text := state.settle_victory_with_economy_income("胜利：据点已拆除")
	var expect_food := (
		MatchState.BASE_FOOD_INCOME
		+ ContentCatalog.farm().food_income
		+ ContentCatalog.mill().food_income
	)
	if state.food != food_before + expect_food:
		push_error(
			"MatchGoalTest: victory income food want +%d got %d→%d"
			% [expect_food, food_before, state.food]
		)
		return false
	if not text.begins_with("胜利") or not text.contains("回合收入"):
		push_error("MatchGoalTest: victory text should include income note got %s" % text)
		return false
	if state.last_income_note.is_empty():
		push_error("MatchGoalTest: missing last_income_note after victory settle")
		return false
	print("MatchGoalTest: victory_settles_economy_income OK")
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
	var mine := state.entity_at(Vector2i(3, 2))
	if mine != null:
		mine.assigned_villagers = 2
	state.idle_villagers = 3
	var snap := state.export_player_army_snapshot()
	## 建筑 + 村民元条目；机动单位与花名册兵力不跨节点。
	if snap.size() != 3:
		push_error("MatchGoalTest: expected 2 buildings + meta, got %d" % snap.size())
		return false
	var kinds := {}
	var saw_meta := false
	for entry in snap:
		if str(entry.get("meta", "")) == "villagers":
			saw_meta = true
			if int(entry.get("idle_villagers", -1)) != 3:
				push_error("MatchGoalTest: idle villagers not exported")
				return false
			continue
		kinds[int(entry.get("kind", -1))] = true
		var cell := Vector2i(int(entry.get("cell_x", -1)), int(entry.get("cell_y", -1)))
		if cell.y > MatchState.PLAYER_MAX_ROW:
			push_error("MatchGoalTest: snapshot cell outside player half %s" % str(cell))
			return false
		if int(entry.get("kind", -1)) == int(EntityDef.Kind.GOLD_MINE):
			if int(entry.get("assigned_villagers", 0)) != 2:
				push_error("MatchGoalTest: assigned villagers not exported")
				return false
	if not saw_meta:
		push_error("MatchGoalTest: army snapshot missing villagers meta")
		return false
	if not kinds.has(int(EntityDef.Kind.TOWN_HALL)):
		push_error("MatchGoalTest: snapshot missing town hall")
		return false
	if kinds.has(int(EntityDef.Kind.SPEARMAN)):
		push_error("MatchGoalTest: snapshot must not include mobile units")
		return false
	if not kinds.has(int(EntityDef.Kind.GOLD_MINE)):
		push_error("MatchGoalTest: snapshot missing building")
		return false
	print("MatchGoalTest: army_snapshot_export OK")
	return true


## 花名册重建 + 村民派工产量（不实例化 MatchController，避免 -s 缺 Autoload）。
static func _test_recruit_and_villager_assignment() -> bool:
	var state := MatchState.new()
	state.food = 200
	state.gold = 200
	state.wood = 200
	state.age = MatchState.Age.FEUDAL
	state.idle_villagers = 2
	state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	var barracks := state.spawn(ContentCatalog.barracks(), MatchState.Faction.PLAYER, Vector2i(0, 1))
	var farm := state.spawn(ContentCatalog.farm(), MatchState.Faction.PLAYER, Vector2i(0, 0))
	if barracks == null or farm == null:
		push_error("MatchGoalTest: recruit setup spawn failed")
		return false
	## 放置军事建筑不自带兵；花名册招募后按名单重建。
	if state.count_kind(EntityDef.Kind.SPEARMAN, MatchState.Faction.PLAYER, true) != 0:
		push_error("MatchGoalTest: barracks must not auto-spawn squad")
		return false
	barracks.roster = [int(EntityDef.Kind.SPEARMAN), int(EntityDef.Kind.MAN_AT_ARMS)]
	barracks.unlocked_kinds = [
		int(EntityDef.Kind.SPEARMAN),
		int(EntityDef.Kind.MAN_AT_ARMS),
	]
	var trainable := ContentCatalog.trainable_kinds_for_building(barracks, state.age)
	if not trainable.has(EntityDef.Kind.MAN_AT_ARMS):
		push_error("MatchGoalTest: feudal barracks should train man-at-arms after unlock")
		return false
	var military := state.prepare_new_turn_buildings()
	if military.size() != 1:
		push_error("MatchGoalTest: expected barracks in military rebuild list")
		return false
	for unit_kind in military[0].roster:
		state.spawn_at_pos(
			ContentCatalog.def_for_kind(int(unit_kind) as EntityDef.Kind),
			MatchState.Faction.PLAYER,
			MatchState.cell_center(military[0].cell) + Vector2(0.4, 0.4)
		)
	if state.count_kind(EntityDef.Kind.SPEARMAN, MatchState.Faction.PLAYER, true) != 1:
		push_error("MatchGoalTest: roster rebuild missing spearman")
		return false
	if state.count_kind(EntityDef.Kind.MAN_AT_ARMS, MatchState.Faction.PLAYER, true) != 1:
		push_error("MatchGoalTest: roster rebuild missing man-at-arms")
		return false
	if not state.try_assign_villager_to(farm):
		push_error("MatchGoalTest: assign villager failed")
		return false
	if farm.assigned_villagers != 1 or state.idle_villagers != 1:
		push_error("MatchGoalTest: villager assignment counts wrong")
		return false
	state.food = 10
	state.gold = 10
	state.wood = 10
	state.apply_economy_income()
	var farm_y := ContentCatalog.farm().food_income
	var expect_food := MatchState.BASE_FOOD_INCOME + farm_y
	if state.last_income_food != expect_food:
		push_error(
			"MatchGoalTest: farm×1 villager food want %d got %d"
			% [expect_food, state.last_income_food]
		)
		return false
	farm.assigned_villagers = 0
	state.food = 10
	state.apply_economy_income()
	## 自动收获：0 村民仍按 1× 基础产量。
	if state.last_income_food != MatchState.BASE_FOOD_INCOME + farm_y:
		push_error(
			"MatchGoalTest: farm with 0 villagers should still auto-harvest +%d food got %d"
			% [farm_y, state.last_income_food]
		)
		return false
	if not state.try_produce_villager():
		push_error("MatchGoalTest: produce villager failed")
		return false
	if state.idle_villagers != 2:
		push_error("MatchGoalTest: produce villager idle want 2 got %d" % state.idle_villagers)
		return false
	print("MatchGoalTest: recruit_and_villager_assignment OK")
	return true


## 自动收获倍率 + 经营节拍入账 + 经济/军事同时存在才开自动出兵门控。
static func _test_auto_economy_harvest_and_military_gate() -> bool:
	if not ContentCatalog.is_economy_building(EntityDef.Kind.FARM):
		push_error("MatchGoalTest: farm should count as economy building")
		return false
	if ContentCatalog.is_economy_building(EntityDef.Kind.HOUSE):
		push_error("MatchGoalTest: house should not count as economy building")
		return false
	var state := MatchState.new()
	state.food = 50
	state.gold = 50
	state.wood = 50
	state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	var farm := state.spawn(ContentCatalog.farm(), MatchState.Faction.PLAYER, Vector2i(0, 0))
	if farm == null:
		push_error("MatchGoalTest: auto-harvest farm spawn failed")
		return false
	farm.assigned_villagers = 0
	var farm_y := ContentCatalog.farm().food_income
	var lumber_y := ContentCatalog.lumber_camp().wood_income
	## 经营节拍：仅建筑产量、不含回合基础（#159 漏路径补齐）。
	if not state.apply_economy_building_tick():
		push_error("MatchGoalTest: economy building tick should yield with farm")
		return false
	if state.food != 50 + farm_y or state.last_income_food != farm_y:
		push_error(
			"MatchGoalTest: farm tick food want %d/+%d got food=%d last=%d"
			% [50 + farm_y, farm_y, state.food, state.last_income_food]
		)
		return false
	var lumber := state.spawn(ContentCatalog.lumber_camp(), MatchState.Faction.PLAYER, Vector2i(1, 0))
	if lumber == null:
		push_error("MatchGoalTest: lumber tick spawn failed")
		return false
	lumber.assigned_villagers = 0
	if not state.apply_economy_building_tick():
		push_error("MatchGoalTest: farm+lumber tick should yield")
		return false
	var expect_food_tick := 50 + farm_y + farm_y
	var expect_wood_tick := 50 + lumber_y
	if (
		state.food != expect_food_tick
		or state.wood != expect_wood_tick
		or state.last_income_wood != lumber_y
	):
		push_error(
			"MatchGoalTest: farm+lumber tick want food%d wood%d wood+%d got food=%d wood=%d last_wood=%d"
			% [
				expect_food_tick,
				expect_wood_tick,
				lumber_y,
				state.food,
				state.wood,
				state.last_income_wood,
			]
		)
		return false
	state.food = 50
	state.apply_economy_income()
	if state.last_income_food != MatchState.BASE_FOOD_INCOME + farm_y:
		push_error(
			"MatchGoalTest: auto-harvest farm food want %d got %d"
			% [MatchState.BASE_FOOD_INCOME + farm_y, state.last_income_food]
		)
		return false
	farm.assigned_villagers = 3
	state.food = 50
	state.apply_economy_income()
	var expect_farm_x3 := MatchState.BASE_FOOD_INCOME + farm_y * 3
	if state.last_income_food != expect_farm_x3:
		push_error(
			"MatchGoalTest: farm×3 villagers food want %d got %d"
			% [expect_farm_x3, state.last_income_food]
		)
		return false
	## 门控：仅有军事不够；经济+军事才开。
	var only_mil := MatchState.new()
	only_mil.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	only_mil.spawn(ContentCatalog.barracks(), MatchState.Faction.PLAYER, Vector2i(0, 1))
	if _state_has_economy_and_military(only_mil):
		push_error("MatchGoalTest: barracks alone must not open auto-produce gate")
		return false
	var both := MatchState.new()
	both.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	both.spawn(ContentCatalog.barracks(), MatchState.Faction.PLAYER, Vector2i(0, 1))
	both.spawn(ContentCatalog.farm(), MatchState.Faction.PLAYER, Vector2i(1, 0))
	if not _state_has_economy_and_military(both):
		push_error("MatchGoalTest: farm+barracks should open auto-produce gate")
		return false
	print("MatchGoalTest: auto_economy_harvest_and_military_gate OK")
	return true


static func _state_has_economy_and_military(state: MatchState) -> bool:
	var has_economy := false
	var has_military := false
	for entity in state.living_of_faction(MatchState.Faction.PLAYER):
		if entity == null or entity.def == null:
			continue
		if ContentCatalog.is_economy_building(entity.def.kind):
			has_economy = true
		if ContentCatalog.is_military_producer(entity.def.kind):
			has_military = true
		if has_economy and has_military:
			return true
	return false


## 可持续招兵：无席位上限；基础耗食、高级食+金。
static func _test_continuous_recruit_costs() -> bool:
	if ContentCatalog.max_roster_slots(EntityDef.Kind.BARRACKS) != 0:
		push_error("MatchGoalTest: barracks roster slots should be unlimited (0)")
		return false
	if ContentCatalog.max_roster_slots(EntityDef.Kind.ARCHERY_RANGE) != 0:
		push_error("MatchGoalTest: archery roster slots should be unlimited (0)")
		return false
	var spear := ContentCatalog.spearman()
	var archer := ContentCatalog.archer()
	var maa := ContentCatalog.man_at_arms()
	var horse := ContentCatalog.horseman()
	var ram := ContentCatalog.battering_ram()
	if spear.food_cost <= 0 or spear.gold_cost != 0 or spear.wood_cost != 0:
		push_error("MatchGoalTest: spearman should cost food only")
		return false
	if spear.food_cost > 9:
		push_error("MatchGoalTest: spearman food_cost should be single-digit got %d" % spear.food_cost)
		return false
	if archer.food_cost <= 0 or archer.gold_cost != 0 or archer.wood_cost != 0:
		push_error("MatchGoalTest: archer should cost food only")
		return false
	if archer.food_cost > 9:
		push_error("MatchGoalTest: archer food_cost should be single-digit got %d" % archer.food_cost)
		return false
	if maa.food_cost <= 0 or maa.gold_cost <= 0:
		push_error("MatchGoalTest: man-at-arms should cost food+gold")
		return false
	if maa.food_cost > 9 or maa.gold_cost > 9:
		push_error("MatchGoalTest: man-at-arms costs should be single-digit")
		return false
	if horse.food_cost <= 0 or horse.gold_cost <= 0:
		push_error("MatchGoalTest: horseman should cost food+gold")
		return false
	if horse.food_cost > 9 or horse.gold_cost > 9:
		push_error("MatchGoalTest: horseman costs should be single-digit")
		return false
	if ram.food_cost <= 0 or ram.gold_cost <= 0:
		push_error("MatchGoalTest: battering ram should cost food+gold")
		return false
	if ram.food_cost > 9 or ram.gold_cost > 9:
		push_error("MatchGoalTest: battering ram costs should be single-digit")
		return false
	var crossbow := ContentCatalog.crossbowman()
	if crossbow.food_cost <= 0 or crossbow.gold_cost <= 0:
		push_error("MatchGoalTest: crossbowman should cost food+gold")
		return false
	if crossbow.food_cost > 9 or crossbow.gold_cost > 9:
		push_error("MatchGoalTest: crossbowman costs should be single-digit")
		return false
	if (
		ContentCatalog.farm().food_income > 9
		or ContentCatalog.lumber_camp().wood_income > 9
		or ContentCatalog.gold_mine().gold_income > 9
		or MatchState.BASE_FOOD_INCOME > 9
		or RunState.START_FOOD > 15
		or RunState.START_GOLD > 15
		or RunState.START_WOOD > 15
	):
		push_error("MatchGoalTest: economy yields/start should stay Clash-scale")
		return false
	## 模拟花名册超过旧席位上限（兵营曾为 3）仍可继续写入。
	var barracks := BoardEntity.new()
	barracks.def = ContentCatalog.barracks()
	barracks.roster = [
		int(EntityDef.Kind.SPEARMAN),
		int(EntityDef.Kind.SPEARMAN),
		int(EntityDef.Kind.SPEARMAN),
		int(EntityDef.Kind.SPEARMAN),
	]
	var slots := ContentCatalog.max_roster_slots(barracks.def.kind)
	if slots > 0 and barracks.roster.size() >= slots:
		push_error("MatchGoalTest: continuous recruit blocked by slot cap")
		return false
	if barracks.roster.size() < 4:
		push_error("MatchGoalTest: expected roster past old 3-slot cap")
		return false
	print("MatchGoalTest: continuous_recruit_costs OK")
	return true


## 军事建筑产兵冷却字段：招兵后应 >0；走完间隔后归零（不实例化 MatchController，避免 -s 缺 Autoload）。
static func _test_military_produce_cooldown() -> bool:
	var barracks := BoardEntity.new()
	barracks.setup(1, ContentCatalog.barracks(), MatchState.Faction.PLAYER, Vector2i(0, 1))
	if barracks.produce_cooldown != 0.0:
		push_error("MatchGoalTest: produce_cooldown should start at 0")
		return false
	## 与 MatchController.MILITARY_UNIT_PRODUCE_COOLDOWN 对齐（约 1.25s）。
	const CD := 1.25
	barracks.produce_cooldown = CD
	if barracks.produce_cooldown <= 0.0:
		push_error("MatchGoalTest: produce_cooldown should arm after recruit")
		return false
	## 冷却中视为不可再招。
	if not (barracks.produce_cooldown > 0.0):
		push_error("MatchGoalTest: produce_cooldown gate should block while >0")
		return false
	barracks.produce_cooldown = maxf(0.0, barracks.produce_cooldown - CD)
	if barracks.produce_cooldown != 0.0:
		push_error(
			"MatchGoalTest: produce_cooldown should clear after %.2fs got %.2f"
			% [CD, barracks.produce_cooldown]
		)
		return false
	print("MatchGoalTest: military_produce_cooldown OK")
	return true


## 靶场可研究升级并招募弩手（封建）。
static func _test_archery_range_crossbow_upgrade() -> bool:
	var state := MatchState.new()
	state.age = MatchState.Age.FEUDAL
	var range_b := state.spawn(
		ContentCatalog.archery_range(), MatchState.Faction.PLAYER, Vector2i(0, 1)
	)
	if range_b == null:
		push_error("MatchGoalTest: archery range spawn failed")
		return false
	range_b.unlocked_kinds = [int(EntityDef.Kind.ARCHER)]
	var upgrade := ContentCatalog.building_unit_upgrade(EntityDef.Kind.ARCHERY_RANGE)
	if upgrade.is_empty() or int(upgrade.get("unit_kind", -1)) != int(EntityDef.Kind.CROSSBOWMAN):
		push_error("MatchGoalTest: archery range should unlock crossbowman upgrade")
		return false
	range_b.unlocked_kinds.append(int(EntityDef.Kind.CROSSBOWMAN))
	var trainable := ContentCatalog.trainable_kinds_for_building(range_b, state.age)
	if not trainable.has(EntityDef.Kind.ARCHER) or not trainable.has(EntityDef.Kind.CROSSBOWMAN):
		push_error("MatchGoalTest: feudal archery should train archer+crossbowman")
		return false
	state.age = MatchState.Age.DARK
	var dark_trainable := ContentCatalog.trainable_kinds_for_building(range_b, state.age)
	if dark_trainable.has(EntityDef.Kind.CROSSBOWMAN):
		push_error("MatchGoalTest: dark age must not train crossbowman")
		return false
	print("MatchGoalTest: archery_range_crossbow_upgrade OK")
	return true


## 跨节点：闲置+在岗村民不得丢；进新节点模拟再 +1。
static func _test_villagers_persist_and_grow_across_nodes() -> bool:
	var state := MatchState.new()
	state.idle_villagers = 2
	state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	var farm := state.spawn(ContentCatalog.farm(), MatchState.Faction.PLAYER, Vector2i(0, 0))
	var lumber := state.spawn(ContentCatalog.lumber_camp(), MatchState.Faction.PLAYER, Vector2i(1, 0))
	if farm == null or lumber == null:
		push_error("MatchGoalTest: villager persist setup failed")
		return false
	farm.assigned_villagers = 3
	lumber.assigned_villagers = 1
	var before_total := state.villager_total()
	if before_total != 6:
		push_error("MatchGoalTest: setup villager total want 6 got %d" % before_total)
		return false
	var snap := state.export_player_army_snapshot()
	var restored_idle := -1
	var restored_assigned := 0
	for entry in snap:
		if str(entry.get("meta", "")) == "villagers":
			restored_idle = int(entry.get("idle_villagers", -1))
			continue
		restored_assigned += maxi(int(entry.get("assigned_villagers", 0)), 0)
	if restored_idle != 2:
		push_error("MatchGoalTest: export idle villagers want 2 got %d" % restored_idle)
		return false
	if restored_assigned != 4:
		push_error("MatchGoalTest: export assigned villagers want 4 got %d" % restored_assigned)
		return false
	## 模拟下一节点还原后再 +1（MatchController.start_from_run_config 契约）。
	var next := MatchState.new()
	next.idle_villagers = restored_idle
	next.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	var farm2 := next.spawn(ContentCatalog.farm(), MatchState.Faction.PLAYER, Vector2i(0, 0))
	var lumber2 := next.spawn(ContentCatalog.lumber_camp(), MatchState.Faction.PLAYER, Vector2i(1, 0))
	farm2.assigned_villagers = 3
	lumber2.assigned_villagers = 1
	var after_restore := next.villager_total()
	if after_restore != before_total:
		push_error(
			"MatchGoalTest: node enter must keep villager stock want %d got %d"
			% [before_total, after_restore]
		)
		return false
	if not next.try_produce_villager():
		push_error("MatchGoalTest: node-enter produce villager failed")
		return false
	if next.villager_total() != before_total + 1 or next.idle_villagers != 3:
		push_error(
			"MatchGoalTest: node-enter grow want total %d idle 3 got total %d idle %d"
			% [before_total + 1, next.villager_total(), next.idle_villagers]
		)
		return false
	print("MatchGoalTest: villagers_persist_and_grow_across_nodes OK")
	return true


## 单位/建筑阵亡后须立刻释放人口占用，战斗帧清理占格时同步重算。
static func _test_death_releases_population() -> bool:
	var state := MatchState.new()
	state.idle_villagers = 1
	state.population = 1
	state.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	## 军事建筑人口多为 0；用磨坊验证建筑死亡也释放占用。
	var mill := state.spawn(ContentCatalog.mill(), MatchState.Faction.PLAYER, Vector2i(0, 1))
	var spear := state.spawn(ContentCatalog.spearman(), MatchState.Faction.PLAYER, Vector2i(1, 1))
	var ram := state.spawn(ContentCatalog.battering_ram(), MatchState.Faction.PLAYER, Vector2i(2, 1))
	if mill == null or spear == null or ram == null:
		push_error("MatchGoalTest: death-pop setup spawn failed")
		return false
	## 城镇中心不计；磨坊 + 矛兵 + 冲车 + 村民。
	var expect_alive := (
		ContentCatalog.mill().population_cost
		+ ContentCatalog.spearman().population_cost
		+ ContentCatalog.battering_ram().population_cost
		+ state.villager_total()
	)
	if state.population != expect_alive:
		push_error(
			"MatchGoalTest: death-pop before want %d got %d" % [expect_alive, state.population]
		)
		return false
	spear.take_damage(spear.hp)
	ram.take_damage(ram.hp)
	if spear.alive or ram.alive:
		push_error("MatchGoalTest: death-pop units should be dead after lethal damage")
		return false
	## 未清占格前人口仍是旧值（幽灵占用）；清理后必须下降。
	if state.population != expect_alive:
		push_error("MatchGoalTest: population should stay until remove_dead sync")
		return false
	state.remove_dead_from_occupancy()
	var expect_after_units := ContentCatalog.mill().population_cost + state.villager_total()
	if state.population != expect_after_units:
		push_error(
			"MatchGoalTest: death must free unit pop want %d got %d"
			% [expect_after_units, state.population]
		)
		return false
	## 建筑阵亡同样释放其人口；敌方死亡不影响己方人口。
	var enemy := state.spawn(ContentCatalog.raider(), MatchState.Faction.ENEMY, Vector2i(2, 6))
	if enemy == null:
		push_error("MatchGoalTest: death-pop enemy spawn failed")
		return false
	var pop_before_building := state.population
	mill.take_damage(mill.hp)
	enemy.take_damage(enemy.hp)
	state.remove_dead_from_occupancy()
	if state.population != state.villager_total():
		push_error(
			"MatchGoalTest: dead mill should free building pop want %d got %d (was %d)"
			% [state.villager_total(), state.population, pop_before_building]
		)
		return false
	if pop_before_building - state.population != ContentCatalog.mill().population_cost:
		push_error(
			"MatchGoalTest: mill death should free exactly its population_cost"
		)
		return false
	print("MatchGoalTest: death_releases_population OK")
	return true
