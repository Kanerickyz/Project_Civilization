extends SceneTree
## GUI 截图：PC-130 新战斗节点开局按军事建筑满员重建小队。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const OUT := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-130-node-squad-reset.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var session = root.get_node_or_null("RunSession")
	if session == null:
		push_error("pc130 capture: RunSession missing")
		quit(1)
		return
	session.begin_run(130)
	## 模拟上一节点战后：兵营仍在，小队只剩 1 名残血矛兵。
	var army := [
		{"kind": int(EntityDef.Kind.TOWN_HALL), "cell_x": 2, "cell_y": 0, "hp": 34},
		{"kind": int(EntityDef.Kind.HOUSE), "cell_x": 4, "cell_y": 0, "hp": 12},
		{"kind": int(EntityDef.Kind.BARRACKS), "cell_x": 0, "cell_y": 1, "hp": 18},
		{"kind": int(EntityDef.Kind.SPEARMAN), "cell_x": 1, "cell_y": 1, "hp": 2},
	]
	session.active.set_army_snapshot(army)
	session.active.gold = 120
	session.active.wood = 50
	session.active.age = RunState.Age.DARK
	var battle_id := _first_battle_id(session.active)
	if battle_id < 0 or not session.enter_battle_node(battle_id):
		push_error("pc130 capture: enter battle failed")
		quit(1)
		return
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc130 capture: match open failed (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.55).timeout
	var controller = _find_match_controller()
	if controller == null:
		push_error("pc130 capture: MatchController missing")
		quit(1)
		return
	var barracks: int = int(
		controller.state.count_kind(EntityDef.Kind.BARRACKS, MatchState.Faction.PLAYER, true)
	)
	var spears: int = int(
		controller.state.count_kind(EntityDef.Kind.SPEARMAN, MatchState.Faction.PLAYER, true)
	)
	if barracks != 1:
		push_error("pc130 capture: expected 1 barracks got %d" % barracks)
		quit(1)
		return
	if spears != 3:
		push_error("pc130 capture: expected full squad 3 spears got %d" % spears)
		quit(1)
		return
	for entity in controller.state.entities:
		if entity == null or not entity.alive:
			continue
		if entity.faction != MatchState.Faction.PLAYER:
			continue
		if entity.def.kind != EntityDef.Kind.SPEARMAN:
			continue
		if int(entity.hp) != int(entity.def.max_hp):
			push_error(
				"pc130 capture: spear not full hp %d/%d" % [entity.hp, entity.def.max_hp]
			)
			quit(1)
			return
	if not _save_shot(OUT):
		quit(1)
		return
	print("PC130_OK %s barracks=%d spears=%d" % [OUT, barracks, spears])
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
		push_error("pc130 capture: no image for %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc130 capture: save failed %s for %s" % [save_err, path])
		return false
	return true
