extends Node
## 远征会话：主菜单直进关卡，胜后自动下一关；在战斗场景间传递 run 状态。


const RUN_MAP_SCENE := "res://scenes/main/run_map.tscn"
const MATCH_SCENE := "res://scenes/main/match.tscn"
const MENU_SCENE := "res://scenes/main/main_menu.tscn"

var active: RunState = null
var pending_node_id: int = -1


func begin_run(p_seed: int = -1) -> RunState:
	var seed_value := p_seed
	if seed_value < 0:
		seed_value = int(Time.get_unix_time_from_system()) ^ int(randi())
	active = RunState.new()
	active.setup(seed_value)
	pending_node_id = -1
	return active


func clear_run() -> void:
	active = null
	pending_node_id = -1


func has_active_run() -> bool:
	return active != null


func is_ongoing() -> bool:
	return active != null and active.outcome == RunState.Outcome.ONGOING


## 开局：进第一场可达战斗。
func enter_first_battle() -> bool:
	return enter_next_battle()


## 进入下一场可达战斗节点；无则返回 false。
func enter_next_battle() -> bool:
	if not is_ongoing():
		return false
	var battle_id := _first_reachable_battle_id()
	if battle_id < 0:
		return false
	return enter_battle_node(battle_id)


func _first_reachable_battle_id() -> int:
	if active == null:
		return -1
	for id in active.reachable_ids():
		var node := active.graph.get_node(id)
		if node != null and node.is_battle():
			return id
	return -1


func enter_battle_node(node_id: int) -> bool:
	if not is_ongoing():
		return false
	var node := active.graph.get_node(node_id)
	if node == null or not node.is_battle():
		return false
	if not active.is_reachable(node_id):
		return false
	pending_node_id = node_id
	return true


func take_pending_battle_config() -> Dictionary:
	if active == null or pending_node_id < 0:
		return {}
	var node := active.graph.get_node(pending_node_id)
	if node == null:
		return {}
	var goal := MatchState.BattleGoal.OUTPOSTS
	if node.type == RunGraph.NodeType.WAVE_BATTLE:
		goal = MatchState.BattleGoal.CLEAR_WAVES
	return {
		"node_id": pending_node_id,
		"goal": goal,
		"outpost_count": node.outpost_count,
		"title": node.title,
		"food": active.food,
		"gold": active.gold,
		"wood": active.wood,
		"age": active.age,
		"difficulty": node.difficulty,
		"is_final": node.type == RunGraph.NodeType.FINAL,
		"army_snapshot": active.army_snapshot.duplicate(true),
	}


func complete_pending_battle(
	won: bool,
	match_food: int,
	match_gold: int,
	match_wood: int,
	match_age: int,
	fail_reason: String = "",
	army_snapshot: Array = []
) -> void:
	if active == null:
		return
	var node_id := pending_node_id
	pending_node_id = -1
	active.sync_resources_from_match(match_food, match_gold, match_wood, match_age)
	if won:
		if node_id >= 0:
			var node := active.graph.get_node(node_id)
			if node != null and node.has_rewards():
				active.apply_node_rewards(node.reward_food, node.reward_gold, node.reward_wood)
		active.set_army_snapshot(army_snapshot)
		if node_id >= 0:
			active.mark_completed(node_id)
	else:
		active.clear_army_snapshot()
		active.fail_run(fail_reason if not fail_reason.is_empty() else "远征失败：主城被毁")
