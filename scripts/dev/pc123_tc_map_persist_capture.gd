extends SceneTree
## GUI 截图：加长节点图、主城可攻战场、阵容携带还原。
## 勿标注 MatchController 等依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const MAP_OUT := MEDIA + "/pc-123-longer-map.png"
const TC_OUT := MEDIA + "/pc-123-tc-attack.png"
const PERSIST_OUT := MEDIA + "/pc-123-army-persist.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var session = root.get_node_or_null("RunSession")
	if session == null:
		push_error("pc123 capture: RunSession missing")
		quit(1)
		return

	## 1) 加长节点图
	session.begin_run(42)
	var err := change_scene_to_file("res://scenes/main/run_map.tscn")
	if err != OK:
		push_error("pc123 capture: run_map open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.7).timeout
	if not _save_shot(MAP_OUT):
		quit(1)
		return
	print("PC123_MAP_OK %s nodes=%d" % [MAP_OUT, session.active.graph.nodes.size()])

	## 2) 主城攻击战场：预放掠夺者靠近主城
	session.begin_run(42)
	var battle_id := _first_battle_id(session.active)
	if battle_id < 0 or not session.enter_battle_node(battle_id):
		push_error("pc123 capture: enter battle failed")
		quit(1)
		return
	err = change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc123 capture: match open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	var controller = _find_match_controller()
	if controller == null:
		push_error("pc123 capture: MatchController missing")
		quit(1)
		return
	controller.state.gold = 200
	controller.state.wood = 120
	controller.state.age = MatchState.Age.FEUDAL
	controller.select_build(EntityDef.Kind.SPEARMAN)
	controller.try_place_at(Vector2i(1, 2))
	controller.select_build(EntityDef.Kind.ARCHER)
	controller.try_place_at(Vector2i(3, 2))
	controller.state.spawn_at_pos(ContentCatalog.raider(), MatchState.Faction.ENEMY, Vector2(2.4, 2.0))
	controller.state.spawn_at_pos(ContentCatalog.raider(), MatchState.Faction.ENEMY, Vector2(1.6, 2.4))
	controller.start_battle()
	await create_timer(1.1).timeout
	if not _save_shot(TC_OUT):
		quit(1)
		return
	print("PC123_TC_OK %s hall_atk=%d" % [TC_OUT, ContentCatalog.town_hall().attack])

	## 3) 阵容持久化：写入快照后进下一战斗开局
	session.begin_run(120)
	var army := [
		{"kind": int(EntityDef.Kind.TOWN_HALL), "cell_x": 2, "cell_y": 0, "hp": 34},
		{"kind": int(EntityDef.Kind.SPEARMAN), "cell_x": 0, "cell_y": 1, "hp": 12},
		{"kind": int(EntityDef.Kind.SPEARMAN), "cell_x": 1, "cell_y": 2, "hp": 10},
		{"kind": int(EntityDef.Kind.ARCHER), "cell_x": 3, "cell_y": 1, "hp": 9},
		{"kind": int(EntityDef.Kind.GOLD_MINE), "cell_x": 4, "cell_y": 2, "hp": 16},
		{"kind": int(EntityDef.Kind.ARROW_TOWER), "cell_x": 0, "cell_y": 3, "hp": 22},
	]
	session.active.set_army_snapshot(army)
	session.active.gold = 90
	session.active.wood = 40
	session.active.age = RunState.Age.FEUDAL
	battle_id = _first_battle_id(session.active)
	if battle_id < 0 or not session.enter_battle_node(battle_id):
		push_error("pc123 capture: persist battle enter failed")
		quit(1)
		return
	err = change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc123 capture: persist match failed")
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.6).timeout
	controller = _find_match_controller()
	if controller == null:
		push_error("pc123 capture: persist controller missing")
		quit(1)
		return
	var living: int = int(controller.state.count_kind(EntityDef.Kind.SPEARMAN, MatchState.Faction.PLAYER, true))
	living += int(controller.state.count_kind(EntityDef.Kind.ARCHER, MatchState.Faction.PLAYER, true))
	living += int(controller.state.count_kind(EntityDef.Kind.GOLD_MINE, MatchState.Faction.PLAYER, true))
	living += int(controller.state.count_kind(EntityDef.Kind.ARROW_TOWER, MatchState.Faction.PLAYER, true))
	if living < 4:
		push_error("pc123 capture: army not restored (extra=%d)" % living)
		quit(1)
		return
	if not _save_shot(PERSIST_OUT):
		quit(1)
		return
	print("PC123_PERSIST_OK %s restored_extra=%d" % [PERSIST_OUT, living])
	print("PC123_CAPTURE_OK")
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


func _find_match_controller():
	var stack: Array = [root]
	while not stack.is_empty():
		var n = stack.pop_back()
		if String(n.get_class()) == "Node" and n.get_script() != null:
			var path := str(n.get_script().resource_path)
			if path.ends_with("match_controller.gd"):
				return n
		if str(n.name) == "MatchController":
			return n
		for c in n.get_children():
			stack.append(c)
	return null


func _save_shot(path: String) -> bool:
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc123 capture: no image for %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc123 capture: save failed %s (%s)" % [path, save_err])
		return false
	return true
