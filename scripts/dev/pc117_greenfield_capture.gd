extends SceneTree
## GUI 截图：对局屏（部署阶段，预放矛兵/金矿/箭塔）。


const OUT_PATH := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-117-greenfield-pve.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc117 capture: failed to open match scene (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.6).timeout
	var match_screen := current_scene as Control
	if match_screen != null:
		var controller: MatchController = match_screen.get_node_or_null("MatchController")
		if controller != null:
			# 截图演示：临时抬资源，展示金矿/箭塔/矛兵同屏
			controller.state.gold = 200
			controller.state.wood = 100
			controller.select_build(EntityDef.Kind.ARROW_TOWER)
			controller.try_place_at(Vector2i(2, 2))
			controller.select_build(EntityDef.Kind.GOLD_MINE)
			controller.try_place_at(Vector2i(3, 1))
			controller.select_build(EntityDef.Kind.SPEARMAN)
			controller.try_place_at(Vector2i(1, 1))
			controller.select_build(EntityDef.Kind.SPEARMAN)
			controller.try_place_at(Vector2i(0, 2))
			controller.begin_deploy_from_economy()
	await process_frame
	await create_timer(0.4).timeout
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc117 capture: no image")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OUT_PATH.get_base_dir())
	var save_err := img.save_png(OUT_PATH)
	if save_err != OK:
		push_error("pc117 capture: save failed %s" % save_err)
		quit(1)
		return
	print("PC117_CAPTURE_OK %s" % OUT_PATH)
	quit(0)
