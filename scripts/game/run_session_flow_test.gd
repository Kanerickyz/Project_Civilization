class_name RunSessionFlowTest
extends RefCounted
## RunSession 进战配置与胜/败写回（需在 SceneTree 下跑，依赖 autoload）。


static func run_all() -> bool:
	var ok := true
	ok = _test_enter_battle_config() and ok
	ok = _test_win_writes_back() and ok
	ok = _test_lose_fails_run() and ok
	ok = _test_army_persists_across_nodes() and ok
	return ok


static func _session() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	return tree.root.get_node_or_null("RunSession")


static func _test_enter_battle_config() -> bool:
	var session := _session()
	if session == null:
		push_error("RunSessionFlowTest: RunSession missing")
		return false
	session.begin_run(120)
	var run: RunState = session.active
	var battle_id := -1
	for id in run.reachable_ids():
		var node := run.graph.get_node(id)
		if node != null and node.is_battle():
			battle_id = id
			break
	if battle_id < 0:
		# seed 120 起点邻接含据点战；若无战斗则强制找任意战斗节点并标记可达路径
		for node in run.graph.nodes:
			if node.is_battle() and node.id != run.graph.final_id:
				battle_id = node.id
				# 若不可达，先完成其前置（起点出边）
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
	var battle_id := -1
	for id in run.reachable_ids():
		var node := run.graph.get_node(id)
		if node != null and node.is_battle():
			battle_id = id
			break
	if battle_id < 0:
		push_error("RunSessionFlowTest: no reachable battle for win test")
		return false
	session.enter_battle_node(battle_id)
	session.complete_pending_battle(true, 70, 95, 55, RunState.Age.FEUDAL, "")
	if run.food != 70 or run.gold != 95 or run.wood != 55 or run.age != RunState.Age.FEUDAL:
		push_error("RunSessionFlowTest: resources/age not written back")
		return false
	if not run.is_completed(battle_id):
		push_error("RunSessionFlowTest: node not marked completed")
		return false
	if run.outcome != RunState.Outcome.ONGOING and battle_id != run.graph.final_id:
		push_error("RunSessionFlowTest: non-final win should stay ongoing")
		return false
	print("RunSessionFlowTest: win_writes_back OK")
	return true


static func _test_lose_fails_run() -> bool:
	var session := _session()
	session.begin_run(55)
	var run: RunState = session.active
	var battle_id := run.reachable_ids()[0]
	# 若首个可达是经营，找战斗或完成经营后找
	var node := run.graph.get_node(battle_id)
	if node != null and not node.is_battle():
		session.complete_economy_node(battle_id, false)
		var next_ids: Array = run.reachable_ids()
		battle_id = -1
		for id in next_ids:
			var n2 := run.graph.get_node(id)
			if n2 != null and n2.is_battle():
				battle_id = id
				break
		if battle_id < 0 and not next_ids.is_empty():
			battle_id = int(next_ids[0])
	if battle_id < 0:
		push_error("RunSessionFlowTest: no battle for lose test")
		return false
	node = run.graph.get_node(battle_id)
	if node == null or not node.is_battle():
		# 强制用 final 作为战斗失败目标
		battle_id = run.graph.final_id
		# 打通路径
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
	var battle_id := -1
	for id in run.reachable_ids():
		var node := run.graph.get_node(id)
		if node != null and node.is_battle():
			battle_id = id
			break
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
	## 找下一场战斗（可能需先完成经营）
	var next_battle := -1
	var guard := 0
	while next_battle < 0 and guard < 12:
		guard += 1
		for id in run.reachable_ids():
			var n := run.graph.get_node(id)
			if n == null:
				continue
			if n.is_battle():
				next_battle = id
				break
			if n.type == RunGraph.NodeType.ECONOMY:
				session.complete_economy_node(id, false)
				break
		if next_battle < 0 and run.reachable_ids().is_empty():
			break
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
