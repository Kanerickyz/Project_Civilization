class_name MatchController
extends Node
## 对局状态机：远征节点经营→部署→自动战；或军队幸存者连续刷怪招兵。


signal state_changed
signal battle_tick_advanced
signal combat_hits(hits: Array)
signal match_finished(result_text: String)

var state: MatchState = MatchState.new()
var selected_kind: EntityDef.Kind = EntityDef.Kind.HOUSE
## 棋盘上选中的己方建筑（招募 / 派工）；-1 表示未选。
var selected_building_id: int = -1
var _running_battle: bool = false
var _ui_emit_accum: float = 0.0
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
	if not _running_battle:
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
	if state.survivor_mode:
		if result.is_empty():
			return
		_finish_battle(result)
		return
	if result.is_empty() and state.battle_time < MatchState.BATTLE_TIME_LIMIT:
		return
	_finish_battle(result)


func start_new_match() -> void:
	_running_battle = false
	_ui_emit_accum = 0.0
	state = MatchState.new()
	state.phase = MatchState.Phase.ECONOMY
	state.round_index = 1
	state.food = 100
	state.gold = 80
	state.wood = 120
	state.age = MatchState.Age.DARK
	state.battle_goal = MatchState.BattleGoal.OUTPOSTS
	state.outpost_count = 2
	state.difficulty = 0
	state.from_run = false
	state.run_node_title = ""
	state.run_is_final = false
	_place_fixed_structures()
	selected_building_id = -1
	state_changed.emit()


func start_from_run_config(config: Dictionary) -> void:
	if bool(config.get("survivor", false)):
		start_survivor_match(config)
		return
	_running_battle = false
	_ui_emit_accum = 0.0
	state = MatchState.new()
	state.phase = MatchState.Phase.ECONOMY
	state.round_index = 1
	state.food = int(config.get("food", 100))
	state.gold = int(config.get("gold", 80))
	state.wood = int(config.get("wood", 120))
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
		## 新战斗节点：建筑/花名册/派工持久化；按花名册重建小队（不回满建筑血）。
		_reset_military_squads_for_new_turn()
		## 跨节点推进：保留村民存量后再 +1（与「每回合经营 +1」对齐）。
		state.try_produce_villager()
	selected_building_id = -1
	state_changed.emit()


## 军队幸存者：无主城，起始小队 + 摇杆控军；立刻连续刷怪；击杀掉金局内招兵。
func start_survivor_match(config: Dictionary = {}) -> void:
	_running_battle = false
	_ui_emit_accum = 0.0
	state = MatchState.new()
	state.survivor_mode = true
	state.battle_goal = MatchState.BattleGoal.SURVIVE
	state.phase = MatchState.Phase.BATTLE
	state.round_index = 1
	state.food = 0
	state.gold = int(config.get("gold", MatchState.SURVIVOR_START_GOLD))
	state.wood = 0
	state.age = MatchState.Age.DARK
	state.outpost_count = 0
	state.difficulty = 0
	state.from_run = false
	state.run_node_title = str(config.get("title", "军队征战"))
	state.run_is_final = false
	state.idle_villagers = 0
	state.army_move_dir = Vector2.ZERO
	_place_survivor_start()
	selected_building_id = -1
	state.battle_time = 0.0
	state.battle_tick = 0
	state.spawned_wave_mask = 0
	## 首波立刻落下，避免空场。
	AutoCombat.spawn_survivor_batch(state, 0, 4)
	_running_battle = true
	state_changed.emit()


func _place_survivor_start() -> void:
	state.reset_board()
	state.survivor_mode = true
	state.battle_goal = MatchState.BattleGoal.SURVIVE
	state.army_move_dir = Vector2.ZERO
	## 无主城：起始军队 3 矛兵，强调「带队」而非守城。
	var origin := Vector2i(2, 1)
	for i in 3:
		_spawn_roster_unit(origin, EntityDef.Kind.SPEARMAN, i)
	state.population = 3
	state.idle_villagers = 0


## 幸存者局内用金币招兵（不经建筑花名册）；出生在军团重心附近。
func try_recruit_survivor(unit_kind: EntityDef.Kind) -> bool:
	if not state.survivor_mode or state.phase != MatchState.Phase.BATTLE:
		return false
	if not ContentCatalog.survivor_recruit_kinds().has(unit_kind):
		return false
	var unit_def := def_for_kind(unit_kind)
	var cost := ContentCatalog.survivor_gold_cost(unit_kind)
	if state.gold < cost:
		return false
	if state.population + unit_def.population_cost > state.population_cap():
		return false
	state.gold -= cost
	var origin_cell := MatchState.pos_to_cell(state.player_army_centroid())
	_spawn_roster_unit(origin_cell, unit_kind, state.population)
	state_changed.emit()
	return true


## 虚拟摇杆 / WASD 写入军团整体移动方向。
func set_army_move_dir(dir: Vector2) -> void:
	if not state.survivor_mode:
		return
	if dir.length_squared() <= 1.0:
		state.army_move_dir = dir
	else:
		state.army_move_dir = dir.normalized()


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
	if state.phase != MatchState.Phase.ECONOMY and state.phase != MatchState.Phase.DEPLOY:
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
	if state.phase != MatchState.Phase.ECONOMY and state.phase != MatchState.Phase.DEPLOY:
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
	if state.phase != MatchState.Phase.DEPLOY and state.phase != MatchState.Phase.ECONOMY:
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
	if state.phase == MatchState.Phase.ECONOMY:
		state.last_income_note = ""
		state.phase = MatchState.Phase.DEPLOY
	state_changed.emit()
	return true


func try_age_up() -> bool:
	if state.phase != MatchState.Phase.ECONOMY and state.phase != MatchState.Phase.DEPLOY:
		return false
	if not state.try_age_up():
		return false
	if not state.can_build_kind(selected_kind):
		selected_kind = EntityDef.Kind.HOUSE
	state_changed.emit()
	return true


## 在选中军事建筑招募 1 名士兵，写入花名册并立即上场。
func try_recruit_unit(unit_kind: EntityDef.Kind) -> bool:
	if state.phase != MatchState.Phase.ECONOMY and state.phase != MatchState.Phase.DEPLOY:
		return false
	var building := selected_building()
	if building == null or not ContentCatalog.is_military_producer(building.def.kind):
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
	_spawn_roster_unit(building.cell, unit_kind, building.roster.size() - 1)
	state_changed.emit()
	return true


## 研究建筑兵种升级（如兵营解锁甲胄兵）。
func try_upgrade_selected_building() -> bool:
	if state.phase != MatchState.Phase.ECONOMY and state.phase != MatchState.Phase.DEPLOY:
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
	if state.phase != MatchState.Phase.ECONOMY and state.phase != MatchState.Phase.DEPLOY:
		return false
	var building := selected_building()
	if building == null:
		return false
	if not state.try_assign_villager_to(building):
		return false
	state_changed.emit()
	return true


func try_unassign_villager() -> bool:
	if state.phase != MatchState.Phase.ECONOMY and state.phase != MatchState.Phase.DEPLOY:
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


## 新回合/新节点：按存活军事建筑花名册重建小队。
func _reset_military_squads_for_new_turn() -> void:
	var military := state.prepare_new_turn_buildings()
	for building in military:
		_spawn_building_squad(building.cell, building.roster)


func begin_deploy_from_economy() -> void:
	if state.phase != MatchState.Phase.ECONOMY:
		return
	state.last_income_note = ""
	selected_building_id = -1
	state.phase = MatchState.Phase.DEPLOY
	state_changed.emit()


func start_battle() -> void:
	if state.phase != MatchState.Phase.DEPLOY and state.phase != MatchState.Phase.ECONOMY:
		return
	state.last_income_note = ""
	selected_building_id = -1
	state.phase = MatchState.Phase.BATTLE
	state.battle_time = 0.0
	state.battle_tick = 0
	state.spawned_wave_mask = 0
	AutoCombat.spawn_enemy_army(state, raider_def)
	_ui_emit_accum = 0.0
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
	## 新回合：清残留敌军机动单位，并按花名册重置小队。
	_reset_military_squads_for_new_turn()
	## 每回合生产 1 名村民。
	state.try_produce_villager()
	selected_building_id = -1
	state.phase = MatchState.Phase.ECONOMY
	## 结算条展示本回合建筑收入，直到进入部署/开战。
	state_changed.emit()


func restart_match() -> void:
	if state.survivor_mode:
		start_survivor_match()
		return
	if state.from_run:
		RunSession.begin_run()
		get_tree().change_scene_to_file(RunSession.RUN_MAP_SCENE)
		return
	start_new_match()


func return_to_run_map() -> void:
	get_tree().change_scene_to_file(RunSession.RUN_MAP_SCENE)


func phase_label() -> String:
	if state.survivor_mode:
		match state.phase:
			MatchState.Phase.BATTLE:
				return "征战"
			MatchState.Phase.RESULT:
				return "结算"
			_:
				return "征战"
	match state.phase:
		MatchState.Phase.ECONOMY:
			return "经营"
		MatchState.Phase.DEPLOY:
			return "部署"
		MatchState.Phase.BATTLE:
			return "自动战"
		MatchState.Phase.RESULT:
			return "结算"
	return "?"


func goal_hint() -> String:
	if state.survivor_mode:
		return "摇杆带队 · 招兵杀敌赚金 · 全灭失败"
	var diff_txt := ""
	if state.from_run and state.difficulty > 0:
		diff_txt = " · 难度%d" % state.difficulty
	match state.battle_goal:
		MatchState.BattleGoal.SURVIVE:
			return "目标：摇杆带队构筑军队"
		MatchState.BattleGoal.CLEAR_WAVES:
			return "目标：歼灭敌军（有限兵力）%s" % diff_txt
		_:
			return "目标：拆除全部据点（%d）%s" % [state.outpost_count, diff_txt]


func _place_fixed_structures() -> void:
	_preserve_run_meta_and_reset_board()
	state.spawn(town_hall_def, MatchState.Faction.PLAYER, Vector2i(2, 0))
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
		## 机动单位不从快照还原：新节点按建筑花名册刷兵。
		if not MatchState.claims_cell(def):
			continue
		if kind == EntityDef.Kind.TOWN_HALL:
			cell = Vector2i(2, 0)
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
		state.spawn(town_hall_def, MatchState.Faction.PLAYER, Vector2i(2, 0))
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
	var slots: Array[Vector2i] = [Vector2i(1, 7), Vector2i(3, 7)]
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
	var from := MatchState.cell_center(preferred) if preferred.x >= 0 else Vector2(2.5, 1.5)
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
			state.result_text = "本回合结束：敌军未歼灭，进入经营"
		else:
			state.result_text = "本回合结束：据点仍在，进入经营"
	else:
		## 胜局也按本回合存活经济建筑结算金木（超时进下回合则在 continue_after_battle）。
		## 根因：PC-127 只挂在「下回合经营」，实战常直接胜利导致收入永不触发。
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
