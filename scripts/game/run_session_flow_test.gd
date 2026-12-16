class_name RunSessionFlowTest
extends RefCounted
## RunSession 进战配置与胜/败写回（需在 SceneTree 下跑，依赖 autoload）。


static func run_all() -> bool:
	var ok := true
	ok = _test_enter_first_battle() and ok
	ok = _test_enter_battle_config() and ok
	ok = _test_win_writes_back() and ok
	ok = _test_win_applies_node_rewards() and ok
	ok = _test_lose_fails_run() and ok
	ok = _test_army_persists_across_nodes() and ok
	ok = _test_win_then_enter_next() and ok
	return ok


static func _test_enter_first_battle() -> bool:
	var session := _session()
	if session == null:
		push_error("RunSessionFlowTest: RunSession missing")
		return false
	session.begin_run(169)
	if not session.enter_first_battle():
		push_error("RunSessionFlowTest: enter_first_battle failed")
		return false
	var config: Dictionary = session.take_pending_battle_config()
	if config.is_empty():
		push_error("RunSessionFlowTest: first battle config empty")
		return false
	var node_id := int(config.get("node_id", -1))
	var node = session.active.graph.get_node(node_id)
	if node == null or not node.is_battle():
		push_error("RunSessionFlowTest: first pending is not a battle")
		return false
	print("RunSessionFlowTest: enter_first_battle OK node=%d" % node_id)
	return true


static func _test_win_then_enter_next() -> bool:
	var session := _session()
	session.begin_run(169)
	var run: RunState = session.active
	var battle_id := _first_reachable_battle(run)
	if battle_id < 0 or not session.enter_battle_node(battle_id):
		push_error("RunSessionFlowTest: no first battle for next-stage test")
		return false
	session.complete_pending_battle(true, 40, 40, 40, RunState.Age.DARK, "")
	if not session.enter_next_battle():
		push_error("RunSessionFlowTest: enter_next_battle after win failed")
		return false
	var config: Dictionary = session.take_pending_battle_config()
	var next_id := int(config.get("node_id", -1))
	if next_id < 0 or next_id == battle_id:
		push_error("RunSessionFlowTest: next battle id invalid (%d after %d)" % [next_id, battle_id])
		return false
	print("RunSessionFlowTest: win_then_enter_next OK %d -> %d" % [battle_id, next_id])
	return true


static func _session() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	return tree.root.get_node_or_null("RunSession")


static func _first_reachable_battle(run: RunState) -> int:
	for id in run.reachable_ids():
		var node := run.graph.get_node(id)
		if node != null and node.is_battle():
			return id
	return -1


static func _test_enter_battle_config() -> bool:
	var session := _session()
	if session == null:
		push_error("RunSessionFlowTest: RunSession missing")
		return false
	session.begin_run(120)
	var run: RunState = session.active
	var battle_id := _first_reachable_battle(run)
	if battle_id < 0:
		for node in run.graph.nodes:
			if node.is_battle() and node.id != run.graph.final_id:
				battle_id = node.id
				if not run.is_reachable(battle_id):
					for pre in run.graph.nodes:
						if battle_id in pre.edges and not run.is_completed(pre.id):
							run.mark_completed(pre.id)
				break
	if battle_id < 0 or not session.enter_battle_node(battle_id):
		push_error("RunSessionFlowTest: enter_battle_node failed")
		return false
	var config: Dictionary = session.take_pending_battle_config()
	if config.is_empty():
		push_error("RunSessionFlowTest: empty battle config")
		return false
	if int(config.get("node_id", -1)) != battle_id:
		push_error("RunSessionFlowTest: wrong node_id in config")
		return false
	if int(config.get("gold", -1)) != run.gold:
		push_error("RunSessionFlowTest: gold not carried")
		return false
	print("RunSessionFlowTest: enter_battle_config OK")
	return true


static func _test_win_writes_back() -> bool:
	var session := _session()
	session.begin_run(120)
	var run: RunState = session.active
	var battle_id := _first_reachable_battle(run)
	if battle_id < 0:
		push_error("RunSessionFlowTest: no reachable battle for win test")
		return false
	var node := run.graph.get_node(battle_id)
	var expect_food := 70 + (node.reward_food if node != null else 0)
	var expect_gold := 95 + (node.reward_gold if node != null else 0)
	var expect_wood := 55 + (node.reward_wood if node != null else 0)
	session.enter_battle_node(battle_id)
	session.complete_pending_battle(true, 70, 95, 55, RunState.Age.FEUDAL, "")
	if run.food != expect_food or run.gold != expect_gold or run.wood != expect_wood:
		push_error(
			"RunSessionFlowTest: resources not written back (+rewards) got %d/%d/%d expect %d/%d/%d"
			% [run.food, run.gold, run.wood, expect_food, expect_gold, expect_wood]
		)
		return false
	if run.age != RunState.Age.FEUDAL:
		push_error("RunSessionFlowTest: age not written back")
		return false
	if not run.is_completed(battle_id):
		push_error("RunSessionFlowTest: node not marked completed")
		return false
	if run.outcome != RunState.Outcome.ONGOING and battle_id != run.graph.final_id:
		push_error("RunSessionFlowTest: non-final win should stay ongoing")
		return false
	print("RunSessionFlowTest: win_writes_back OK")
	return true


static func _test_win_applies_node_rewards() -> bool:
	var session := _session()
	session.begin_run(42)
	var run: RunState = session.active
	var battle_id := _first_reachable_battle(run)
	if battle_id < 0:
		push_error("RunSessionFlowTest: no battle for reward test")
		return false
	var node := run.graph.get_node(battle_id)
	if node == null or not node.has_rewards():
		push_error("RunSessionFlowTest: node lacks rewards")
		return false
	session.enter_battle_node(battle_id)
	session.complete_pending_battle(true, 10, 20, 30, RunState.Age.DARK, "")
	if (
		run.food != 10 + node.reward_food
		or run.gold != 20 + node.reward_gold
		or run.wood != 30 + node.reward_wood
	):
		push_error(
			"RunSessionFlowTest: node rewards not applied food=%d gold=%d wood=%d"
			% [run.food, run.gold, run.wood]
		)
		return false
	print(
		"RunSessionFlowTest: win_applies_node_rewards OK +%d/%d/%d"
		% [node.reward_food, node.reward_gold, node.reward_wood]
	)
	return true


static func _test_lose_fails_run() -> bool:
	var session := _session()
	session.begin_run(55)
	var run: RunState = session.active
	var battle_id := _first_reachable_battle(run)
	if battle_id < 0:
		battle_id = run.graph.final_id
		for n in run.graph.nodes:
			if not run.is_completed(n.id) and n.id != battle_id:
				run.mark_completed(n.id)
	session.enter_battle_node(battle_id)
	session.complete_pending_battle(false, 10, 10, 5, RunState.Age.DARK, "失败：主城被毁")
	if run.outcome != RunState.Outcome.LOST:
		push_error("RunSessionFlowTest: lose did not fail run")
		return false
	session.begin_run(55)
	var fresh: RunState = session.active
	if fresh.gold != RunState.START_GOLD or fresh.outcome != RunState.Outcome.ONGOING:
		push_error("RunSessionFlowTest: restart did not reset")
		return false
	if fresh.has_army_snapshot():
		push_error("RunSessionFlowTest: restart should clear army snapshot")
		return false
	print("RunSessionFlowTest: lose_fails_run OK")
	return true


static func _test_army_persists_across_nodes() -> bool:
	var session := _session()
	session.begin_run(120)
	var run: RunState = session.active
	var battle_id := _first_reachable_battle(run)
	if battle_id < 0:
		push_error("RunSessionFlowTest: no battle for army persist")
		return false
	session.enter_battle_node(battle_id)
	var army := [
		{"kind": int(EntityDef.Kind.TOWN_HALL), "cell_x": 2, "cell_y": 0, "hp": 17},
		{"kind": int(EntityDef.Kind.GOLD_MINE), "cell_x": 3, "cell_y": 1, "hp": 9},
	]
	session.complete_pending_battle(true, 88, 88, 44, RunState.Age.DARK, "", army)
	if not run.has_army_snapshot() or run.army_snapshot.size() != 2:
		push_error("RunSessionFlowTest: army not stored after win")
		return false
	var stored_hp := {}
	for entry in run.army_snapshot:
		stored_hp[int(entry.get("kind", -1))] = int(entry.get("hp", -1))
	if int(stored_hp.get(int(EntityDef.Kind.TOWN_HALL), -1)) != 17:
		push_error("RunSessionFlowTest: town hall hp not stored")
		return false
	if int(stored_hp.get(int(EntityDef.Kind.GOLD_MINE), -1)) != 9:
		push_error("RunSessionFlowTest: gold mine hp not stored")
		return false
	var next_battle := _first_reachable_battle(run)
	if next_battle < 0:
		push_error("RunSessionFlowTest: no follow-up battle for persist check")
		return false
	session.enter_battle_node(next_battle)
	var config: Dictionary = session.take_pending_battle_config()
	var carried: Array = config.get("army_snapshot", []) as Array
	if carried.size() != 2:
		push_error("RunSessionFlowTest: army not carried into next battle config")
		return false
	var carried_hp := {}
	for entry in carried:
		carried_hp[int(entry.get("kind", -1))] = int(entry.get("hp", -1))
	if int(carried_hp.get(int(EntityDef.Kind.TOWN_HALL), -1)) != 17:
		push_error("RunSessionFlowTest: town hall hp not carried")
		return false
	if int(carried_hp.get(int(EntityDef.Kind.GOLD_MINE), -1)) != 9:
		push_error("RunSessionFlowTest: gold mine hp not carried")
		return false
	print("RunSessionFlowTest: army_persists_across_nodes OK")
	return true
