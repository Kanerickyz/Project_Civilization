extends SceneTree
## GUI 截图：三资源 HUD、加长节点图、后期高压战斗。
## 勿标注 MatchController 等依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/opt/cursor/artifacts"
const MAIN_OUT := MEDIA + "/pc-133-resources-map-difficulty.png"
const MAP_OUT := MEDIA + "/pc-133-longer-map.png"
const HUD_OUT := MEDIA + "/pc-133-three-resources.png"
const HARD_OUT := MEDIA + "/pc-133-hard-battle.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var session = root.get_node_or_null("RunSession")
	if session == null:
		push_error("pc133 capture: RunSession missing")
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(MEDIA)
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)

	## 1) 加长节点图
	session.begin_run(42)
	var err := change_scene_to_file("res://scenes/main/run_map.tscn")
	if err != OK:
		push_error("pc133 capture: run_map open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.8).timeout
	if not _save_shot(MAP_OUT):
		quit(1)
		return
	var node_count: int = session.active.graph.nodes.size()
	var depth: int = session.active.graph.max_col()
	print("PC133_MAP_OK %s nodes=%d depth=%d" % [MAP_OUT, node_count, depth])

	## 2) 三资源 HUD（经营阶段）
	session.begin_run(42)
	var battle_id := _first_battle_id(session.active)
	if battle_id < 0 or not session.enter_battle_node(battle_id):
		push_error("pc133 capture: enter battle failed")
		quit(1)
		return
	err = change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc133 capture: match open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	var controller = _find_match_controller()
	if controller == null:
		push_error("pc133 capture: MatchController missing")
		quit(1)
		return
	controller.state.food = 160
	controller.state.gold = 90
	controller.state.wood = 220
	controller.select_build(EntityDef.Kind.FARM)
	controller.try_place_at(Vector2i(0, 1))
	controller.select_build(EntityDef.Kind.LUMBER_CAMP)
	controller.try_place_at(Vector2i(1, 1))
	controller.select_build(EntityDef.Kind.GOLD_MINE)
	controller.try_place_at(Vector2i(3, 1))
	controller.select_build(EntityDef.Kind.BARRACKS)
	controller.try_place_at(Vector2i(4, 1))
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.5).timeout
	if not _save_shot(HUD_OUT):
		quit(1)
		return
	## 主合集文件用资源 HUD。
	if not _copy_file(HUD_OUT, MAIN_OUT):
		push_error("pc133 capture: main copy failed")
		quit(1)
		return
	print(
		"PC133_HUD_OK %s food=%d gold=%d wood=%d"
		% [HUD_OUT, controller.state.food, controller.state.gold, controller.state.wood]
	)

	## 3) 后期高压战斗（高 difficulty）
	session.begin_run(99)
	var hard_id := _deepest_battle_id(session.active)
	if hard_id < 0:
		push_error("pc133 capture: no deep battle")
		quit(1)
		return
	## 打通到该节点的前置。
	_unlock_path_to(session.active, hard_id)
	if not session.enter_battle_node(hard_id):
		push_error("pc133 capture: enter hard battle failed")
		quit(1)
		return
	err = change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc133 capture: hard match open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	controller = _find_match_controller()
	if controller == null:
		push_error("pc133 capture: hard MatchController missing")
		quit(1)
		return
	controller.state.food = 200
	controller.state.gold = 120
	controller.state.wood = 180
	controller.state.age = MatchState.Age.FEUDAL
	controller.select_build(EntityDef.Kind.BARRACKS)
	controller.try_place_at(Vector2i(0, 2))
	controller.select_build(EntityDef.Kind.ARCHERY_RANGE)
	controller.try_place_at(Vector2i(4, 2))
	controller.start_battle()
	await create_timer(1.2).timeout
	var enemy_n: int = controller.state.count_living_raiders()
	if not _save_shot(HARD_OUT):
		quit(1)
		return
	print(
		"PC133_HARD_OK %s difficulty=%d enemies=%d"
		% [HARD_OUT, controller.state.difficulty, enemy_n]
	)

	_copy_file(MAP_OUT, ARTIFACTS + "/pc-133-longer-map.png")
	_copy_file(HUD_OUT, ARTIFACTS + "/pc-133-three-resources.png")
	_copy_file(HARD_OUT, ARTIFACTS + "/pc-133-hard-battle.png")
	_copy_file(MAIN_OUT, ARTIFACTS + "/pc-133-resources-map-difficulty.png")
	print("PC133_ALL_OK main=%s" % MAIN_OUT)
	quit(0)


func _first_battle_id(run) -> int:
	for id in run.reachable_ids():
		var node = run.graph.get_node(id)
		if node != null and node.is_battle():
			return id
	for node in run.graph.nodes:
		if node.is_battle() and node.id != run.graph.final_id:
			if not run.is_reachable(node.id):
				for pre in run.graph.nodes:
					if node.id in pre.edges and not run.is_completed(pre.id):
						run.mark_completed(pre.id)
			return node.id
	return -1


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
	## 简化：完成非目标、非终局节点，使目标可达（截图用）。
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
		push_error("pc133 capture: null image for %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc133 capture: save failed %s (%s)" % [path, save_err])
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
