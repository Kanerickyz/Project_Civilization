class_name RunGraphTest
extends RefCounted
## 线性关卡序列生成与可达性断言。


static func run_all() -> bool:
	var ok := true
	ok = _test_generate_reproducible() and ok
	ok = _test_linear_chain() and ok
	ok = _test_path_to_final() and ok
	ok = _test_battle_rewards_differ() and ok
	ok = _test_economy_and_age() and ok
	ok = _test_fail_clears_progress() and ok
	ok = _test_army_snapshot_clears_on_fail() and ok
	return ok


static func _test_generate_reproducible() -> bool:
	var a := RunGraph.generate(42)
	var b := RunGraph.generate(42)
	## 线性：起点 + 16 战 + 终局 = 18。
	if a.nodes.size() != 18 or b.nodes.size() != 18:
		push_error("RunGraphTest: expected linear 18 stages, got %d" % a.nodes.size())
		return false
	if a.start_id != 0:
		push_error("RunGraphTest: bad start")
		return false
	var final_node := a.get_node(a.final_id)
	if final_node == null or final_node.type != RunGraph.NodeType.FINAL:
		push_error("RunGraphTest: bad final")
		return false
	for i in a.nodes.size():
		var na: RunGraph.NodeData = a.nodes[i]
		var nb: RunGraph.NodeData = b.nodes[i]
		if (
			na.type != nb.type
			or na.title != nb.title
			or na.reward_food != nb.reward_food
			or na.reward_gold != nb.reward_gold
			or na.reward_wood != nb.reward_wood
		):
			push_error("RunGraphTest: seed not reproducible")
			return false
	print("RunGraphTest: generate_reproducible OK (%d stages)" % a.nodes.size())
	return true


static func _test_linear_chain() -> bool:
	var depths: Array[int] = []
	for seed_v in [1, 7, 42, 99, 120]:
		var g := RunGraph.generate(seed_v)
		depths.append(g.max_col())
		if g.max_col() != 17:
			push_error("RunGraphTest: expected depth col=17, got %d seed=%d" % [g.max_col(), seed_v])
			return false
		if g.nodes.size() != 18:
			push_error("RunGraphTest: expected 18 nodes, got %d seed=%d" % [g.nodes.size(), seed_v])
			return false
		if g.max_row() != 1:
			push_error("RunGraphTest: linear chain should be single lane, max_row=%d" % g.max_row())
			return false
		var types := {}
		for i in g.nodes.size():
			var node: RunGraph.NodeData = g.nodes[i]
			if node.type == RunGraph.NodeType.ECONOMY:
				push_error("RunGraphTest: economy node should not generate seed=%d" % seed_v)
				return false
			if node.col != i or node.id != i:
				push_error("RunGraphTest: non-linear id/col seed=%d i=%d" % [seed_v, i])
				return false
			if node.row != 1:
				push_error("RunGraphTest: expected single lane row=1 seed=%d" % seed_v)
				return false
			## 每关至多一条出边，且指向下一关（终局无出边）。
			if i < g.nodes.size() - 1:
				if node.edges.size() != 1 or int(node.edges[0]) != i + 1:
					push_error(
						"RunGraphTest: expected edge %d→%d, got %s seed=%d"
						% [i, i + 1, str(node.edges), seed_v]
					)
					return false
			elif not node.edges.is_empty():
				push_error("RunGraphTest: final should have no edges seed=%d" % seed_v)
				return false
			## 难度随关卡序号非降。
			if i > 0:
				var prev: RunGraph.NodeData = g.nodes[i - 1]
				if node.difficulty < prev.difficulty:
					push_error(
						"RunGraphTest: difficulty dropped col=%d %d→%d seed=%d"
						% [i, prev.difficulty, node.difficulty, seed_v]
					)
					return false
			types[node.type] = true
		if not types.has(RunGraph.NodeType.OUTPOST_BATTLE):
			push_error("RunGraphTest: missing outpost battle seed=%d" % seed_v)
			return false
		if not types.has(RunGraph.NodeType.WAVE_BATTLE):
			push_error("RunGraphTest: missing wave battle seed=%d" % seed_v)
			return false
		## 任意时刻至多一关可达。
		var run := RunState.new()
		run.setup(seed_v)
		var reach := run.reachable_ids()
		if reach.size() != 1:
			push_error("RunGraphTest: linear should have exactly 1 reachable, got %s" % str(reach))
			return false
	print("RunGraphTest: linear_chain OK depths=%s" % str(depths))
	return true


static func _test_path_to_final() -> bool:
	var run := RunState.new()
	run.setup(7)
	if not run.is_completed(0):
		push_error("RunGraphTest: start not completed")
		return false
	var reach := run.reachable_ids()
	if reach.is_empty():
		push_error("RunGraphTest: no reachable after start")
		return false
	# 线性：一路打到终局
	var guard := 0
	while run.outcome == RunState.Outcome.ONGOING and guard < 80:
		guard += 1
		var next_ids := run.reachable_ids()
		if next_ids.is_empty():
			push_error("RunGraphTest: stuck before final")
			return false
		if next_ids.size() != 1:
			push_error("RunGraphTest: branching reachable during linear path: %s" % str(next_ids))
			return false
		var pick := next_ids[0]
		var node := run.graph.get_node(pick)
		if node == null or not node.is_battle():
			push_error("RunGraphTest: reachable non-battle node id=%d" % pick)
			return false
		run.apply_node_rewards(node.reward_food, node.reward_gold, node.reward_wood)
		run.mark_completed(pick)
	if run.outcome != RunState.Outcome.WON:
		push_error("RunGraphTest: did not win after completing path")
		return false
	print("RunGraphTest: path_to_final OK")
	return true


static func _test_battle_rewards_differ() -> bool:
	var g := RunGraph.generate(42)
	var profiles: Dictionary = {}
	var battle_count := 0
	for node in g.nodes:
		if not node.is_battle():
			continue
		battle_count += 1
		if not node.has_rewards():
			push_error("RunGraphTest: battle node missing rewards id=%d" % node.id)
			return false
		var key := "%d/%d/%d" % [node.reward_food, node.reward_gold, node.reward_wood]
		profiles[key] = true
		var summary := node.reward_summary()
		if summary.is_empty() or not summary.begins_with("+食") or not summary.contains("·木"):
			push_error("RunGraphTest: bad reward_summary id=%d text=%s" % [node.id, summary])
			return false
	## 线性 17 场战斗（含终局）。
	if battle_count != 17:
		push_error("RunGraphTest: expected 17 battle stages, got %d" % battle_count)
		return false
	if profiles.size() < 3:
		push_error("RunGraphTest: rewards not differentiated enough (%d profiles)" % profiles.size())
		return false
	## 至少出现一种偏食 / 偏金 / 偏木（主资源明显高于另两项）。
	var saw_food := false
	var saw_gold := false
	var saw_wood := false
	for node in g.nodes:
		if not node.is_battle():
			continue
		## 个位奖励：主资源至少比另两项高 2。
		if node.reward_food >= node.reward_gold + 2 and node.reward_food >= node.reward_wood + 2:
			saw_food = true
		if node.reward_gold >= node.reward_food + 2 and node.reward_gold >= node.reward_wood + 2:
			saw_gold = true
		if node.reward_wood >= node.reward_food + 2 and node.reward_wood >= node.reward_gold + 2:
			saw_wood = true
	if not (saw_food and saw_gold and saw_wood):
		push_error(
			"RunGraphTest: missing focused rewards food=%s gold=%s wood=%s"
			% [saw_food, saw_gold, saw_wood]
		)
		return false
	print("RunGraphTest: battle_rewards_differ OK profiles=%d" % profiles.size())
	return true


static func _test_economy_and_age() -> bool:
	var run := RunState.new()
	run.setup(99)
	if run.can_build_kind(EntityDef.Kind.ARROW_TOWER):
		push_error("RunGraphTest: tower unlocked in dark age")
		return false
	run.gold = 200
	run.wood = 200
	if not run.try_age_up():
		push_error("RunGraphTest: age up failed")
		return false
	if run.age != RunState.Age.FEUDAL:
		push_error("RunGraphTest: age not feudal")
		return false
	if not run.can_build_kind(EntityDef.Kind.ARROW_TOWER):
		push_error("RunGraphTest: tower still locked after feudal")
		return false
	print("RunGraphTest: economy_and_age OK")
	return true


static func _test_fail_clears_progress() -> bool:
	var run := RunState.new()
	run.setup(3)
	run.gold = 120
	run.mark_completed(run.reachable_ids()[0])
	run.fail_run("失败：主城被毁")
	if run.outcome != RunState.Outcome.LOST:
		push_error("RunGraphTest: fail outcome missing")
		return false
	var fresh := RunState.new()
	fresh.setup(3)
	if fresh.gold != RunState.START_GOLD:
		push_error("RunGraphTest: new run should reset gold")
		return false
	if fresh.is_completed(1):
		push_error("RunGraphTest: new run should not keep progress")
		return false
	print("RunGraphTest: fail_clears_progress OK")
	return true


static func _test_army_snapshot_clears_on_fail() -> bool:
	var run := RunState.new()
	run.setup(11)
	run.set_army_snapshot([
		{"kind": int(EntityDef.Kind.TOWN_HALL), "cell_x": 2, "cell_y": 0, "hp": 40},
		{"kind": int(EntityDef.Kind.SPEARMAN), "cell_x": 1, "cell_y": 1, "hp": 12},
	])
	if not run.has_army_snapshot():
		push_error("RunGraphTest: snapshot missing after set")
		return false
	run.fail_run("失败：主城被毁")
	run.clear_army_snapshot()
	if run.has_army_snapshot():
		push_error("RunGraphTest: snapshot should clear on fail path")
		return false
	var fresh := RunState.new()
	fresh.setup(11)
	if fresh.has_army_snapshot():
		push_error("RunGraphTest: new run should start without army")
		return false
	print("RunGraphTest: army_snapshot_clears_on_fail OK")
	return true
