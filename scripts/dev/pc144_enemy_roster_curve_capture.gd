extends SceneTree
## GUI 截图：敌军编制随深度演进（终局混编）+ 人数受控。
## 勿标注 MatchController 等依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/opt/cursor/artifacts"
const MAIN_OUT := MEDIA + "/pc-144-enemy-roster-curve.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var session = root.get_node_or_null("RunSession")
	if session == null:
		push_error("pc144 capture: RunSession missing")
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(MEDIA)
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)

	session.begin_run(99)
	var hard_id := _deepest_battle_id(session.active)
	if hard_id < 0:
		push_error("pc144 capture: no deep battle")
		quit(1)
		return
	_unlock_path_to(session.active, hard_id)
	if not session.enter_battle_node(hard_id):
		push_error("pc144 capture: enter hard battle failed")
		quit(1)
		return
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc144 capture: match open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	var controller = _find_match_controller()
	if controller == null:
		push_error("pc144 capture: MatchController missing")
		quit(1)
		return
	controller.state.food = 240
	controller.state.gold = 160
	controller.state.wood = 200
	controller.state.age = MatchState.Age.FEUDAL
	controller.select_build(EntityDef.Kind.BARRACKS)
	controller.try_place_at(Vector2i(0, 2))
	controller.select_build(EntityDef.Kind.ARCHERY_RANGE)
	controller.try_place_at(Vector2i(4, 2))
	controller.select_build(EntityDef.Kind.ARROW_TOWER)
	controller.try_place_at(Vector2i(2, 1))
	controller.start_battle()
	await create_timer(1.35).timeout
	var enemy_n: int = controller.state.count_living_raiders()
	var diff: int = controller.state.difficulty
	## 终局混编人数受控（约 14，封顶 16）。
	if enemy_n < 10 or enemy_n > 16:
		push_error("pc144 capture: expected controlled late army 10..16, got %d" % enemy_n)
		quit(1)
		return
	var kind_counts: Dictionary = {}
	for ent in controller.state.entities:
		if ent == null or not ent.alive:
			continue
		if ent.faction != MatchState.Faction.ENEMY or ent.def == null or ent.def.is_building:
			continue
		var k := int(ent.def.kind)
		kind_counts[k] = int(kind_counts.get(k, 0)) + 1
	var need := [
		int(EntityDef.Kind.HORSEMAN),
		int(EntityDef.Kind.CROSSBOWMAN),
		int(EntityDef.Kind.MAN_AT_ARMS),
	]
	for k in need:
		if not kind_counts.has(k):
			push_error("pc144 capture: late mix missing kind %d in %s" % [k, str(kind_counts)])
			quit(1)
			return
	if not _save_shot(MAIN_OUT):
		quit(1)
		return
	_copy_file(MAIN_OUT, ARTIFACTS + "/pc-144-enemy-roster-curve.png")
	print(
		"PC144_ROSTER_OK %s difficulty=%d enemies=%d kinds=%s"
		% [MAIN_OUT, diff, enemy_n, str(kind_counts)]
	)
	quit(0)


func _deepest_battle_id(run) -> int:
	var best_id := -1
	var best_diff := -1
	for node in run.graph.nodes:
		if not node.is_battle():
			continue
		if node.difficulty > best_diff:
			best_diff = node.difficulty
			best_id = node.id
	return best_id


func _unlock_path_to(run, target_id: int) -> void:
	for node in run.graph.nodes:
		if node.id == target_id:
			continue
		if node.type == RunGraph.NodeType.FINAL and node.id != target_id:
			continue
		if not run.is_completed(node.id):
			run.mark_completed(node.id)
	run.outcome = RunState.Outcome.ONGOING
	run.status_text = ""
	run.completed.erase(target_id)


func _find_match_controller():
	var stack: Array = [root]
	while not stack.is_empty():
		var n = stack.pop_back()
		if n == null:
			continue
		if str(n.get_class()) == "Node" or n is Node:
			if n.get_script() != null:
				var path := str(n.get_script().resource_path)
				if path.ends_with("match_controller.gd"):
					return n
		for c in n.get_children():
			stack.append(c)
	return null


func _save_shot(path: String) -> bool:
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc144 capture: null image for %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc144 capture: save failed %s (%s)" % [path, save_err])
		return false
	return true


func _copy_file(src: String, dst: String) -> bool:
	var bytes := FileAccess.get_file_as_bytes(src)
	if bytes.is_empty():
		return false
	var f := FileAccess.open(dst, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	f.close()
	return true
