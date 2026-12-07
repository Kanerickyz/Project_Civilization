class_name MatchController
extends Node
## 经营 → 部署 → 自动战 状态机。


signal state_changed
signal battle_tick_advanced
signal match_finished(result_text: String)

const BATTLE_TICK_SEC := 0.35

var state: MatchState = MatchState.new()
var selected_kind: EntityDef.Kind = EntityDef.Kind.SPEARMAN
var _battle_accum: float = 0.0
var _running_battle: bool = false

var town_hall_def: EntityDef = ContentCatalog.town_hall()
var outpost_def: EntityDef = ContentCatalog.outpost()
var gold_mine_def: EntityDef = ContentCatalog.gold_mine()
var arrow_tower_def: EntityDef = ContentCatalog.arrow_tower()
var spearman_def: EntityDef = ContentCatalog.spearman()
var raider_def: EntityDef = ContentCatalog.raider()


func _ready() -> void:
	start_new_match()


func _process(delta: float) -> void:
	if not _running_battle:
		return
	_battle_accum += delta
	while _battle_accum >= BATTLE_TICK_SEC and _running_battle:
		_battle_accum -= BATTLE_TICK_SEC
		_advance_battle_tick()


func start_new_match() -> void:
	_running_battle = false
	_battle_accum = 0.0
	state = MatchState.new()
	state.phase = MatchState.Phase.ECONOMY
	state.round_index = 1
	state.gold = 80
	state.wood = 40
	_place_fixed_structures()
	state_changed.emit()


func def_for_kind(kind: EntityDef.Kind) -> EntityDef:
	match kind:
		EntityDef.Kind.GOLD_MINE:
			return gold_mine_def
		EntityDef.Kind.ARROW_TOWER:
			return arrow_tower_def
		EntityDef.Kind.SPEARMAN:
			return spearman_def
		_:
			return spearman_def


func select_build(kind: EntityDef.Kind) -> void:
	if state.phase != MatchState.Phase.ECONOMY and state.phase != MatchState.Phase.DEPLOY:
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
	if not state.try_spend(def):
		return false
	var spawned := state.spawn(def, MatchState.Faction.PLAYER, cell)
	if spawned == null:
		state.refund_spend(def)
		return false
	if state.phase == MatchState.Phase.ECONOMY:
		state.phase = MatchState.Phase.DEPLOY
	state_changed.emit()
	return true


func begin_deploy_from_economy() -> void:
	if state.phase != MatchState.Phase.ECONOMY:
		return
	state.phase = MatchState.Phase.DEPLOY
	state_changed.emit()


func start_battle() -> void:
	if state.phase != MatchState.Phase.DEPLOY and state.phase != MatchState.Phase.ECONOMY:
		return
	state.phase = MatchState.Phase.BATTLE
	state.battle_tick = 0
	_battle_accum = 0.0
	_running_battle = true
	state_changed.emit()


func continue_after_battle() -> void:
	if state.phase != MatchState.Phase.RESULT:
		return
	if not state.result_text.is_empty() and state.result_text.begins_with("胜利"):
		return
	if not state.result_text.is_empty() and state.result_text.begins_with("失败"):
		return
	# 平局/时限：进入下一回合经营
	state.round_index += 1
	state.result_text = ""
	state.battle_tick = 0
	state.apply_economy_income()
	state.phase = MatchState.Phase.ECONOMY
	state_changed.emit()


func restart_match() -> void:
	start_new_match()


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


func _place_fixed_structures() -> void:
	state.reset_board()
	state.spawn(town_hall_def, MatchState.Faction.PLAYER, Vector2i(2, 0))
	state.spawn(outpost_def, MatchState.Faction.ENEMY, Vector2i(1, 7))
	state.spawn(outpost_def, MatchState.Faction.ENEMY, Vector2i(3, 7))
	# reset_board cleared population; town hall does not count
	state.population = 0
	state.gold = 80
	state.wood = 40


func _advance_battle_tick() -> void:
	AutoCombat.step_battle(state, raider_def)
	battle_tick_advanced.emit()
	var result := AutoCombat.evaluate_result(state)
	if result.is_empty() and state.battle_tick < MatchState.BATTLE_TICK_LIMIT:
		state_changed.emit()
		return
	_running_battle = false
	state.phase = MatchState.Phase.RESULT
	if result.is_empty():
		state.result_text = "本回合结束：据点仍在，进入经营"
	else:
		state.result_text = result
		match_finished.emit(result)
	state_changed.emit()
