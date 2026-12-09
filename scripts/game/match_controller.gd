class_name MatchController
extends Node
## 经营 → 部署 → 自动战 状态机（可接入远征节点目标）。


signal state_changed
signal battle_tick_advanced
signal combat_hits(hits: Array)
signal match_finished(result_text: String)

var state: MatchState = MatchState.new()
var selected_kind: EntityDef.Kind = EntityDef.Kind.HOUSE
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
	state_changed.emit()


func start_from_run_config(config: Dictionary) -> void:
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
		## 新战斗节点：建筑存在与残血持久化；仅按存活军事建筑满员重建小队（不回满建筑血）。
		_reset_military_squads_for_new_turn()
	state_changed.emit()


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
	state_changed.emit()


func try_place_at(cell: Vector2i) -> bool:
	if state.phase != MatchState.Phase.DEPLOY and state.phase != MatchState.Phase.ECONOMY:
		return false
	if not state.is_player_half(cell):
		return false
	if state.occupancy.has(cell):
		return false
	var def := def_for_kind(selected_kind)
	var squad := ContentCatalog.squad_for_building(selected_kind, state.age)
	var squad_pop := ContentCatalog.squad_population_cost(selected_kind, state.age)
	var squad_food := ContentCatalog.squad_food_cost(selected_kind, state.age)
	if not state.try_spend(def, squad_pop, squad_food):
		return false
	var spawned := state.spawn(def, MatchState.Faction.PLAYER, cell)
	if spawned == null:
		state.refund_spend(def, squad_food)
		return false
	_spawn_building_squad(cell, squad)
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


## 军事建筑落成后，在建筑旁连续坐标展开绑定小队（不占格）。
func _spawn_building_squad(origin: Vector2i, squad: Array[EntityDef.Kind]) -> void:
	var origin_pos := MatchState.cell_center(origin)
	var n := squad.size()
	for i in n:
		var unit_def := def_for_kind(squad[i])
		var angle := (float(i) + 0.25) * TAU / float(maxi(n, 1))
		var ring := 0.58 + float(int(i / 6)) * 0.32
		var offset := Vector2(cos(angle) * ring, 0.42 + absf(sin(angle)) * ring * 0.55)
		offset.x = clampf(offset.x, -1.1, 1.1)
		var spawn_pos := state.clamp_world_pos(origin_pos + offset)
		state.spawn_at_pos(unit_def, MatchState.Faction.PLAYER, spawn_pos)


## 新回合经营：按存活军事建筑全量重建绑定小队。
func _reset_military_squads_for_new_turn() -> void:
	var military := state.prepare_new_turn_buildings()
	for building in military:
		var squad := ContentCatalog.squad_for_building(building.def.kind, state.age)
		_spawn_building_squad(building.cell, squad)


func begin_deploy_from_economy() -> void:
	if state.phase != MatchState.Phase.ECONOMY:
		return
	state.last_income_note = ""
	state.phase = MatchState.Phase.DEPLOY
	state_changed.emit()


func start_battle() -> void:
	if state.phase != MatchState.Phase.DEPLOY and state.phase != MatchState.Phase.ECONOMY:
		return
	state.last_income_note = ""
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
	## 新回合：清残留敌军机动单位，并按存活军事建筑重置绑定小队。
	_reset_military_squads_for_new_turn()
	state.phase = MatchState.Phase.ECONOMY
	## 结算条展示本回合建筑收入，直到进入部署/开战。
	state_changed.emit()


func restart_match() -> void:
	if state.from_run:
		RunSession.begin_run()
		get_tree().change_scene_to_file(RunSession.RUN_MAP_SCENE)
		return
	start_new_match()


func return_to_run_map() -> void:
	get_tree().change_scene_to_file(RunSession.RUN_MAP_SCENE)


func phase_label() -> String:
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
	var diff_txt := ""
	if state.from_run and state.difficulty > 0:
		diff_txt = " · 难度%d" % state.difficulty
	match state.battle_goal:
		MatchState.BattleGoal.CLEAR_WAVES:
			return "目标：歼灭敌军（有限兵力）%s" % diff_txt
		_:
			return "目标：拆除全部据点（%d）%s" % [state.outpost_count, diff_txt]


func _place_fixed_structures() -> void:
	_preserve_run_meta_and_reset_board()
	state.spawn(town_hall_def, MatchState.Faction.PLAYER, Vector2i(2, 0))
	_place_enemy_outposts()
	state.population = 0


func _place_from_army_snapshot(snapshot: Array) -> void:
	_preserve_run_meta_and_reset_board()
	var has_hall := false
	var pop := 0
	for entry in snapshot:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var kind := int(entry.get("kind", -1)) as EntityDef.Kind
		var cell := Vector2i(int(entry.get("cell_x", 0)), int(entry.get("cell_y", 0)))
		var def := def_for_kind(kind)
		if kind == EntityDef.Kind.RAIDER or kind == EntityDef.Kind.OUTPOST:
			continue
		## 机动单位不从快照还原：新节点由军事建筑满员刷兵（见 start_from_run_config）。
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
		if kind == EntityDef.Kind.TOWN_HALL:
			has_hall = true
		elif def.population_cost > 0:
			pop += def.population_cost
	if not has_hall:
		state.spawn(town_hall_def, MatchState.Faction.PLAYER, Vector2i(2, 0))
	_place_enemy_outposts()
	state.population = pop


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
