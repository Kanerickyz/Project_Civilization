class_name MatchController
extends Node
## 即时战状态机：进关即开战；建造/自动产兵与交锋并行；远征胜后自动下一关。


signal state_changed
signal battle_tick_advanced
signal combat_hits(hits: Array)
signal match_finished(result_text: String)

## 即时战中：经济建筑按间隔自动收获；有经济+军事时按间隔自动出兵。
const AUTO_PRODUCE_INTERVAL := 1.25
## 军事建筑每产出 1 名单位后的冷却（自动/手动共用）；避免瞬间刷满。
const MILITARY_UNIT_PRODUCE_COOLDOWN := 1.25

var state: MatchState = MatchState.new()
var selected_kind: EntityDef.Kind = EntityDef.Kind.HOUSE
## 棋盘上选中的己方建筑（招募 / 派工）；-1 表示未选。
var selected_building_id: int = -1
var _running_battle: bool = false
var _ui_emit_accum: float = 0.0
var _auto_produce_accum: float = 0.0
var _defs: Dictionary = {}

var town_hall_def: EntityDef = ContentCatalog.town_hall()
var outpost_def: EntityDef = ContentCatalog.outpost()
var raider_def: EntityDef = ContentCatalog.raider()


func _ready() -> void:
	var config := RunSession.take_pending_battle_config()
	if not config.is_empty():
		start_from_run_config(config)
	else:
		start_new_match()


func _process(delta: float) -> void:
	if state.phase == MatchState.Phase.RESULT:
		return
	## 即时战与经营并存：战斗中仍自动收获/出兵。
	if state.is_buildable_phase():
		_tick_auto_production(delta)
	if not _running_battle or state.phase != MatchState.Phase.BATTLE:
		return
	var hits := AutoCombat.process_battle(state, delta, raider_def)
	if not hits.is_empty():
		combat_hits.emit(hits)
	_ui_emit_accum += delta
	if _ui_emit_accum >= 1.0 / 30.0:
		_ui_emit_accum = 0.0
		battle_tick_advanced.emit()
		state_changed.emit()
	var result := AutoCombat.evaluate_result(state)
	if result.is_empty() and state.battle_time < MatchState.BATTLE_TIME_LIMIT:
		return
	_finish_battle(result)


func start_new_match() -> void:
	_running_battle = false
	_ui_emit_accum = 0.0
	_auto_produce_accum = 0.0
	state = MatchState.new()
	state.phase = MatchState.Phase.ECONOMY
	state.round_index = 1
	state.food = RunState.START_FOOD
	state.gold = RunState.START_GOLD
	state.wood = RunState.START_WOOD
	state.age = MatchState.Age.DARK
	state.battle_goal = MatchState.BattleGoal.OUTPOSTS
	state.outpost_count = 2
	state.difficulty = 0
	state.from_run = false
	state.run_node_title = ""
	state.run_is_final = false
	_place_fixed_structures()
	selected_building_id = -1
	_begin_realtime_battle()


func start_from_run_config(config: Dictionary) -> void:
	_running_battle = false
	_ui_emit_accum = 0.0
	_auto_produce_accum = 0.0
	state = MatchState.new()
	state.phase = MatchState.Phase.ECONOMY
	state.round_index = 1
	state.food = int(config.get("food", RunState.START_FOOD))
	state.gold = int(config.get("gold", RunState.START_GOLD))
	state.wood = int(config.get("wood", RunState.START_WOOD))
	state.age = int(config.get("age", MatchState.Age.DARK))
	state.battle_goal = int(config.get("goal", MatchState.BattleGoal.OUTPOSTS)) as MatchState.BattleGoal
	state.outpost_count = int(config.get("outpost_count", 2))
	state.difficulty = int(config.get("difficulty", 0))
	state.from_run = true
	state.run_node_title = str(config.get("title", "战斗节点"))
	state.run_is_final = bool(config.get("is_final", false))
	var snapshot: Array = config.get("army_snapshot", []) as Array
	if snapshot.is_empty():
		_place_fixed_structures()
	else:
		_place_from_army_snapshot(snapshot)
		## 新战斗节点：只还原建筑（残血/解锁/派工）；空编开局，绝不按花名册刷兵、不带上局机动单位。
		_clear_military_rosters_for_new_node()
		## 跨节点推进：保留村民存量后再 +1。
		state.try_produce_villager()
	selected_building_id = -1
	_begin_realtime_battle()


func def_for_kind(kind: EntityDef.Kind) -> EntityDef:
	if kind == EntityDef.Kind.TOWN_HALL:
		return town_hall_def
	if kind == EntityDef.Kind.OUTPOST:
		return outpost_def
	if kind == EntityDef.Kind.RAIDER:
		return raider_def
	if _defs.has(kind):
		return _defs[kind] as EntityDef
	var def := ContentCatalog.def_for_kind(kind)
	_defs[kind] = def
	return def


func select_build(kind: EntityDef.Kind) -> void:
	if not state.is_buildable_phase():
		return
	if not state.can_build_kind(kind):
		return
	selected_kind = kind
	selected_building_id = -1
	state_changed.emit()


func selected_building() -> BoardEntity:
	if selected_building_id < 0:
		return null
	var entity := state.get_entity(selected_building_id)
	if entity == null or not entity.alive or entity.faction != MatchState.Faction.PLAYER:
		return null
	if entity.def == null or not entity.def.is_building:
		return null
	return entity


func select_building_at(cell: Vector2i) -> bool:
	if not state.is_buildable_phase():
		return false
	var entity := state.entity_at(cell)
	if entity == null or not entity.alive:
		return false
	if entity.faction != MatchState.Faction.PLAYER or not entity.def.is_building:
		return false
	if entity.def.kind == EntityDef.Kind.TOWN_HALL:
		## 主城仅展示村民信息，仍可选。
		pass
	selected_building_id = entity.id
	state_changed.emit()
	return true


func clear_building_selection() -> void:
	if selected_building_id < 0:
		return
	selected_building_id = -1
	state_changed.emit()


func try_place_at(cell: Vector2i) -> bool:
	if not state.is_buildable_phase():
		return false
	if not state.is_player_half(cell):
		return false
	## 点到己方建筑 → 管理面板，不建造。
	if state.occupancy.has(cell):
		return select_building_at(cell)
	var def := def_for_kind(selected_kind)
	## 只扣建筑造价；士兵在建筑内另花资源招募。
	if not state.try_spend(def, 0, 0):
		return false
	var spawned := state.spawn(def, MatchState.Faction.PLAYER, cell)
	if spawned == null:
		state.refund_spend(def, 0)
		return false
	_init_building_management(spawned)
	selected_building_id = spawned.id
	state.last_income_note = ""
	state_changed.emit()
	return true


func try_age_up() -> bool:
	if not state.is_buildable_phase():
		return false
	if not state.try_age_up():
		return false
	if not state.can_build_kind(selected_kind):
		selected_kind = EntityDef.Kind.HOUSE
	state_changed.emit()
	return true


## 在选中军事建筑招募 1 名士兵，写入花名册并立即上场。
func try_recruit_unit(unit_kind: EntityDef.Kind) -> bool:
	if not state.is_buildable_phase():
		return false
	var building := selected_building()
	if not _recruit_unit_at(building, unit_kind):
		return false
	state_changed.emit()
	return true


## 即时战/经营：经济建筑按间隔自动收获；有经济+军事时再自动出兵（资源够则持续）。
func _tick_auto_production(delta: float) -> void:
	_tick_military_produce_cooldowns(delta)
	_auto_produce_accum += delta
	if _auto_produce_accum < AUTO_PRODUCE_INTERVAL:
		return
	_auto_produce_accum = 0.0
	var any := false
	## #159 漏路径：经济建筑须走同一节拍，不依赖军事门控。
	if state.apply_economy_building_tick():
		any = true
	if player_has_economy_and_military():
		for entity in state.living_of_faction(MatchState.Faction.PLAYER):
			if entity == null or entity.def == null:
				continue
			if not ContentCatalog.is_military_producer(entity.def.kind):
				continue
			if _try_auto_recruit_from(entity):
				any = true
	if any:
		state_changed.emit()


## 军事建筑产兵冷却倒计时（自动/手动共用）。
func _tick_military_produce_cooldowns(delta: float) -> void:
	if delta <= 0.0:
		return
	for entity in state.living_of_faction(MatchState.Faction.PLAYER):
		if entity == null or entity.def == null:
			continue
		if not ContentCatalog.is_military_producer(entity.def.kind):
			continue
		if entity.produce_cooldown <= 0.0:
			continue
		entity.produce_cooldown = maxf(0.0, entity.produce_cooldown - delta)


func player_has_economy_and_military() -> bool:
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


## 每个军事建筑优先自动招默认解锁兵种（列表首位）。
func _try_auto_recruit_from(building: BoardEntity) -> bool:
	if building == null or not building.alive or building.def == null:
		return false
	var trainable := ContentCatalog.trainable_kinds_for_building(building, state.age)
	if trainable.is_empty():
		return false
	return _recruit_unit_at(building, trainable[0])


func _recruit_unit_at(building: BoardEntity, unit_kind: EntityDef.Kind) -> bool:
	if building == null or not building.alive or building.def == null:
		return false
	if not ContentCatalog.is_military_producer(building.def.kind):
		return false
	## 单位与单位之间冷却：CD 未结束不可再招（含手动连点）。
	if building.produce_cooldown > 0.0:
		return false
	var trainable := ContentCatalog.trainable_kinds_for_building(building, state.age)
	if not trainable.has(unit_kind):
		return false
	## 席位上限 0 = 可持续招兵；仅当配置了正数席位时才封顶。
	var slots := ContentCatalog.max_roster_slots(building.def.kind)
	if slots > 0 and building.roster.size() >= slots:
		return false
	var unit_def := def_for_kind(unit_kind)
	if state.gold < unit_def.gold_cost or state.wood < unit_def.wood_cost:
		return false
	if state.food < unit_def.food_cost:
		return false
	if state.population + unit_def.population_cost > state.population_cap():
		return false
	state.food -= unit_def.food_cost
	state.gold -= unit_def.gold_cost
	state.wood -= unit_def.wood_cost
	building.roster.append(int(unit_kind))
	building.produce_cooldown = MILITARY_UNIT_PRODUCE_COOLDOWN
	_spawn_roster_unit(building.cell, unit_kind, building.roster.size() - 1)
	return true


## 研究建筑兵种升级（如兵营解锁甲胄兵）。
func try_upgrade_selected_building() -> bool:
	if not state.is_buildable_phase():
		return false
	var building := selected_building()
	if building == null or not ContentCatalog.is_military_producer(building.def.kind):
		return false
	var upgrade := ContentCatalog.building_unit_upgrade(building.def.kind)
	if upgrade.is_empty():
		return false
	var unit_kind := int(upgrade.get("unit_kind", -1)) as EntityDef.Kind
	var min_age := int(upgrade.get("min_age", 1))
	if state.age < min_age:
		return false
	for raw in building.unlocked_kinds:
		if int(raw) == int(unit_kind):
			return false
	var food_cost := int(upgrade.get("food_cost", 0))
	var gold_cost := int(upgrade.get("gold_cost", 0))
	var wood_cost := int(upgrade.get("wood_cost", 0))
	if state.food < food_cost or state.gold < gold_cost or state.wood < wood_cost:
		return false
	state.food -= food_cost
	state.gold -= gold_cost
	state.wood -= wood_cost
	building.unlocked_kinds.append(int(unit_kind))
	state_changed.emit()
	return true


func try_assign_villager() -> bool:
	if not state.is_buildable_phase():
		return false
	var building := selected_building()
	if building == null:
		return false
	if not state.try_assign_villager_to(building):
		return false
	state_changed.emit()
	return true


func try_unassign_villager() -> bool:
	if not state.is_buildable_phase():
		return false
	var building := selected_building()
	if building == null:
		return false
	if not state.try_unassign_villager_from(building):
		return false
	state_changed.emit()
	return true


func _init_building_management(building: BoardEntity) -> void:
	if building == null or building.def == null:
		return
	building.roster.clear()
	building.unlocked_kinds.clear()
	building.assigned_villagers = 0
	for unit_kind in ContentCatalog.default_unlocked_kinds(building.def.kind, state.age):
		building.unlocked_kinds.append(int(unit_kind))


## 按花名册在建筑旁展开士兵（不占格）。
func _spawn_building_squad(origin: Vector2i, squad: Array) -> void:
	var n := squad.size()
	for i in n:
		var unit_kind := int(squad[i]) as EntityDef.Kind
		_spawn_roster_unit(origin, unit_kind, i)


func _spawn_roster_unit(origin: Vector2i, unit_kind: EntityDef.Kind, index: int) -> void:
	var origin_pos := MatchState.cell_center(origin)
	var unit_def := def_for_kind(unit_kind)
	var angle := (float(index) + 0.25) * TAU / float(maxi(index + 1, 3))
	var ring := 0.58 + float(int(index / 6)) * 0.32
	var offset := Vector2(cos(angle) * ring, 0.42 + absf(sin(angle)) * ring * 0.55)
	offset.x = clampf(offset.x, -1.1, 1.1)
	var spawn_pos := state.clamp_world_pos(origin_pos + offset)
	state.spawn_at_pos(unit_def, MatchState.Faction.PLAYER, spawn_pos)


## 同节点「下回合经营」：按存活军事建筑花名册重建小队（跨节点禁止走此路径）。
func _reset_military_squads_for_new_turn() -> void:
	var military := state.prepare_new_turn_buildings()
	for building in military:
		_spawn_building_squad(building.cell, building.roster)


## 跨节点开局：清空军事花名册，保证场上无上一节点兵力（自动产兵从空编重新招）。
func _clear_military_rosters_for_new_node() -> void:
	for entity in state.living_of_faction(MatchState.Faction.PLAYER):
		if entity == null or entity.def == null:
			continue
		if not ContentCatalog.is_military_producer(entity.def.kind):
			continue
		entity.roster.clear()
		entity.produce_cooldown = 0.0


## 兼容旧 UI/截图脚本：即时制下直接开战。
func begin_deploy_from_economy() -> void:
	if state.phase == MatchState.Phase.BATTLE:
		return
	_begin_realtime_battle()


## 进关即调用；也可被旧入口/截图脚本显式调用。
func start_battle() -> void:
	if state.phase == MatchState.Phase.RESULT:
		return
	_begin_realtime_battle()


func _begin_realtime_battle() -> void:
	state.last_income_note = ""
	selected_building_id = -1
	state.phase = MatchState.Phase.BATTLE
	state.battle_time = 0.0
	state.battle_tick = 0
	state.spawned_wave_mask = 0
	AutoCombat.prepare_enemy_spawn_queue(state)
	_ui_emit_accum = 0.0
	_auto_produce_accum = 0.0
	_running_battle = true
	state_changed.emit()


func continue_after_battle() -> void:
	if state.phase != MatchState.Phase.RESULT:
		return
	if not state.result_text.is_empty() and state.result_text.begins_with("胜利"):
		return
	if not state.result_text.is_empty() and state.result_text.begins_with("失败"):
		return
	state.round_index += 1
	state.result_text = ""
	state.battle_time = 0.0
	state.battle_tick = 0
	state.spawned_wave_mask = 0
	state.apply_economy_income()
	## 超时续战：清残留敌军机动单位，并按花名册重置小队。
	_reset_military_squads_for_new_turn()
	state.try_produce_villager()
	selected_building_id = -1
	_auto_produce_accum = 0.0
	## 即时制：续战再次自动开战，无需点「开战」。
	_begin_realtime_battle()


func restart_match() -> void:
	if state.from_run:
		## 整局重开：直进第 1 关，不经选关屏。
		RunSession.begin_run()
		if RunSession.enter_first_battle():
			get_tree().change_scene_to_file(RunSession.MATCH_SCENE)
		else:
			get_tree().change_scene_to_file(RunSession.MENU_SCENE)
		return
	start_new_match()


## 胜后：非终局自动进下一关；终局/无下一关回主菜单。败局由 restart/menu 处理。
func advance_after_victory() -> void:
	if not state.from_run:
		return
	if RunSession.is_ongoing() and RunSession.enter_next_battle():
		get_tree().change_scene_to_file(RunSession.MATCH_SCENE)
		return
	RunSession.clear_run()
	get_tree().change_scene_to_file(RunSession.MENU_SCENE)


## 兼容旧调用名：等同 advance_after_victory。
func return_to_run_map() -> void:
	advance_after_victory()



func phase_label() -> String:
	match state.phase:
		MatchState.Phase.ECONOMY:
			return "经营"
		MatchState.Phase.DEPLOY:
			return "部署"
		MatchState.Phase.BATTLE:
			return "即时战"
		MatchState.Phase.RESULT:
			return "结算"
	return "?"


func goal_hint() -> String:
	var diff_txt := ""
	if state.from_run and state.difficulty > 0:
		diff_txt = " · 难度%d" % state.difficulty
	var pending := state.enemy_spawn_remaining()
	var pending_txt := ""
	if state.phase == MatchState.Phase.BATTLE and pending > 0:
		pending_txt = " · 待援%d" % pending
	match state.battle_goal:
		MatchState.BattleGoal.CLEAR_WAVES:
			return "目标：歼灭敌军（逐步来袭）%s%s" % [diff_txt, pending_txt]
		_:
			return "目标：拆除全部据点（%d）%s%s" % [state.outpost_count, diff_txt, pending_txt]


func _place_fixed_structures() -> void:
	_preserve_run_meta_and_reset_board()
	state.spawn(town_hall_def, MatchState.Faction.PLAYER, MatchState.town_hall_cell())
	_place_enemy_outposts()
	## 开局 1 名闲置村民占人口。
	state.idle_villagers = maxi(state.idle_villagers, 1)
	state.population = state.villager_total()


func _place_from_army_snapshot(snapshot: Array) -> void:
	_preserve_run_meta_and_reset_board()
	var has_hall := false
	var pop := 0
	var restored_idle := 1
	for entry in snapshot:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		if str(entry.get("meta", "")) == "villagers":
			restored_idle = maxi(int(entry.get("idle_villagers", 1)), 0)
			continue
		var kind := int(entry.get("kind", -1)) as EntityDef.Kind
		var cell := Vector2i(int(entry.get("cell_x", 0)), int(entry.get("cell_y", 0)))
		var def := def_for_kind(kind)
		if kind == EntityDef.Kind.RAIDER or kind == EntityDef.Kind.OUTPOST:
			continue
		## 机动单位不从快照还原：新节点空编，由当局重新产兵。
		if not MatchState.claims_cell(def):
			continue
		if kind == EntityDef.Kind.TOWN_HALL:
			cell = MatchState.town_hall_cell()
		elif not state.is_player_half(cell) or state.occupancy.has(cell):
			cell = _find_free_player_cell(cell)
		if cell.x < 0:
			continue
		var spawned := state.spawn(def, MatchState.Faction.PLAYER, cell)
		if spawned == null:
			continue
		var hp := int(entry.get("hp", def.max_hp))
		spawned.hp = clampi(hp, 1, def.max_hp)
		var roster_raw: Array = entry.get("roster", []) as Array
		spawned.roster.clear()
		for raw in roster_raw:
			spawned.roster.append(int(raw))
		var unlocked_raw: Array = entry.get("unlocked_kinds", []) as Array
		spawned.unlocked_kinds.clear()
		if unlocked_raw.is_empty():
			for unit_kind in ContentCatalog.default_unlocked_kinds(kind, state.age):
				spawned.unlocked_kinds.append(int(unit_kind))
		else:
			for raw2 in unlocked_raw:
				spawned.unlocked_kinds.append(int(raw2))
		spawned.assigned_villagers = maxi(int(entry.get("assigned_villagers", 0)), 0)
		if kind == EntityDef.Kind.TOWN_HALL:
			has_hall = true
		elif def.population_cost > 0:
			pop += def.population_cost
	if not has_hall:
		state.spawn(town_hall_def, MatchState.Faction.PLAYER, MatchState.town_hall_cell())
	_place_enemy_outposts()
	state.idle_villagers = restored_idle
	state.population = pop + state.villager_total()


func _preserve_run_meta_and_reset_board() -> void:
	var keep_food := state.food
	var keep_gold := state.gold
	var keep_wood := state.wood
	var keep_age := state.age
	var keep_goal := state.battle_goal
	var keep_outposts := state.outpost_count
	var keep_difficulty := state.difficulty
	var keep_from_run := state.from_run
	var keep_title := state.run_node_title
	var keep_final := state.run_is_final
	var keep_idle := state.idle_villagers
	state.reset_board()
	state.food = keep_food
	state.gold = keep_gold
	state.wood = keep_wood
	state.age = keep_age
	state.battle_goal = keep_goal
	state.outpost_count = keep_outposts
	state.difficulty = keep_difficulty
	state.from_run = keep_from_run
	state.run_node_title = keep_title
	state.run_is_final = keep_final
	state.idle_villagers = keep_idle


func _place_enemy_outposts() -> void:
	if state.battle_goal != MatchState.BattleGoal.OUTPOSTS:
		return
	var top := MatchState.ROWS - 1
	var slots: Array[Vector2i] = [
		Vector2i(1, top),
		Vector2i(MatchState.COLS - 2, top),
	]
	var n := clampi(state.outpost_count, 1, slots.size())
	for i in n:
		var cell := slots[i]
		if state.occupancy.has(cell):
			continue
		state.spawn(outpost_def, MatchState.Faction.ENEMY, cell)


func _find_free_player_cell(preferred: Vector2i) -> Vector2i:
	if state.is_player_half(preferred) and not state.occupancy.has(preferred):
		return preferred
	var best := Vector2i(-1, -1)
	var best_d := 1e9
	var from := (
		MatchState.cell_center(preferred)
		if preferred.x >= 0
		else MatchState.cell_center(MatchState.town_hall_cell())
	)
	for y in range(MatchState.PLAYER_MAX_ROW + 1):
		for x in MatchState.COLS:
			var cell := Vector2i(x, y)
			if state.occupancy.has(cell):
				continue
			var d := MatchState.cell_center(cell).distance_squared_to(from)
			if d < best_d:
				best_d = d
				best = cell
	return best


func _finish_battle(result: String) -> void:
	_running_battle = false
	state.snap_mobile_units_to_grid()
	state.phase = MatchState.Phase.RESULT
	if result.is_empty():
		if state.battle_goal == MatchState.BattleGoal.CLEAR_WAVES:
			state.result_text = "超时：敌军未歼灭，可继续作战"
		else:
			state.result_text = "超时：据点仍在，可继续作战"
	else:
		## 胜局也按存活经济建筑结算金木（超时续战则在 continue_after_battle）。
		if result.begins_with("胜利"):
			state.result_text = state.settle_victory_with_economy_income(result)
		else:
			state.result_text = result
		if state.from_run:
			var won := result.begins_with("胜利")
			var army: Array = state.export_player_army_snapshot() if won else []
			RunSession.complete_pending_battle(
				won,
				state.food,
				state.gold,
				state.wood,
				state.age,
				result if not won else "",
				army
			)
		match_finished.emit(result)
	state_changed.emit()
