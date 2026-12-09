extends SceneTree
## GUI 截图：PC-131 跨节点保留建筑残血，仅军事小队满员重置。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const OUT := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-131-building-hp-persist.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var session = root.get_node_or_null("RunSession")
	if session == null:
		push_error("pc131 capture: RunSession missing")
		quit(1)
		return
	session.begin_run(131)
	## 上一节点战后：建筑残血保留；战损矛兵条目应被忽略并满员重建。
	var army := [
		{"kind": int(EntityDef.Kind.TOWN_HALL), "cell_x": 2, "cell_y": 0, "hp": 17},
		{"kind": int(EntityDef.Kind.HOUSE), "cell_x": 4, "cell_y": 0, "hp": 5},
		{"kind": int(EntityDef.Kind.BARRACKS), "cell_x": 0, "cell_y": 1, "hp": 9},
		{"kind": int(EntityDef.Kind.SPEARMAN), "cell_x": 1, "cell_y": 1, "hp": 2},
	]
	session.active.set_army_snapshot(army)
	session.active.gold = 120
	session.active.wood = 50
	session.active.age = RunState.Age.DARK
	var battle_id := _first_battle_id(session.active)
	if battle_id < 0 or not session.enter_battle_node(battle_id):
		push_error("pc131 capture: enter battle failed")
		quit(1)
		return
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc131 capture: match open failed (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.55).timeout
	var controller = _find_match_controller()
	if controller == null:
		push_error("pc131 capture: MatchController missing")
		quit(1)
		return
	var hall_hp := -1
	var barracks_hp := -1
	var house_hp := -1
	var spears := 0
	for entity in controller.state.entities:
		if entity == null or not entity.alive:
			continue
		if entity.faction != MatchState.Faction.PLAYER:
			continue
		match entity.def.kind:
			EntityDef.Kind.TOWN_HALL:
				hall_hp = int(entity.hp)
			EntityDef.Kind.BARRACKS:
				barracks_hp = int(entity.hp)
			EntityDef.Kind.HOUSE:
				house_hp = int(entity.hp)
			EntityDef.Kind.SPEARMAN:
				spears += 1
				if int(entity.hp) != int(entity.def.max_hp):
					push_error(
						"pc131 capture: spear not full hp %d/%d" % [entity.hp, entity.def.max_hp]
					)
					quit(1)
					return
	if hall_hp != 17 or barracks_hp != 9 or house_hp != 5:
		push_error(
			"pc131 capture: building hp not persisted hall=%d barracks=%d house=%d"
			% [hall_hp, barracks_hp, house_hp]
		)
		quit(1)
		return
	if spears != 3:
		push_error("pc131 capture: expected full squad 3 spears got %d" % spears)
		quit(1)
		return
	if not _save_shot(OUT):
		quit(1)
		return
	print(
		"PC131_OK %s hall=%d barracks=%d house=%d spears=%d"
		% [OUT, hall_hp, barracks_hp, house_hp, spears]
	)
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
		if str(n.name) == "MatchController":
			return n
		if String(n.get_class()) == "Node" and n.get_script() != null:
			var path := str(n.get_script().resource_path)
			if path.ends_with("match_controller.gd"):
				return n
		for c in n.get_children():
			stack.append(c)
	return null


func _save_shot(path: String) -> bool:
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc131 capture: no image for %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc131 capture: save failed %s for %s" % [save_err, path])
		return false
	return true
