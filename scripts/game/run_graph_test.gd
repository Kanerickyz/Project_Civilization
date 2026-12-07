class_name RunGraphTest
extends RefCounted
## 节点图生成与可达性断言。


static func run_all() -> bool:
	var ok := true
	ok = _test_generate_reproducible() and ok
	ok = _test_path_to_final() and ok
	ok = _test_economy_and_age() and ok
	ok = _test_fail_clears_progress() and ok
	return ok


static func _test_generate_reproducible() -> bool:
	var a := RunGraph.generate(42)
	var b := RunGraph.generate(42)
	if a.nodes.size() != 5 or b.nodes.size() != 5:
		push_error("RunGraphTest: expected 5 nodes")
		return false
	if a.final_id != 4 or a.start_id != 0:
		push_error("RunGraphTest: bad start/final")
		return false
	for i in a.nodes.size():
		if a.nodes[i].type != b.nodes[i].type:
			push_error("RunGraphTest: seed not reproducible")
			return false
	print("RunGraphTest: generate_reproducible OK")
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
	# BFS complete path
	var guard := 0
	while run.outcome == RunState.Outcome.ONGOING and guard < 8:
		guard += 1
		var next_ids := run.reachable_ids()
		if next_ids.is_empty():
			push_error("RunGraphTest: stuck before final")
			return false
		var pick := next_ids[0]
		var node := run.graph.get_node(pick)
		if node.type == RunGraph.NodeType.ECONOMY:
			run.apply_supply()
			run.mark_completed(pick)
		else:
			run.mark_completed(pick)
	if run.outcome != RunState.Outcome.WON:
		push_error("RunGraphTest: did not win after completing path")
		return false
	print("RunGraphTest: path_to_final OK")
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
