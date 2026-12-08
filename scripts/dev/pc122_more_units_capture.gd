extends SceneTree
## GUI 截图：封建兵种栏 + 多兵种部署同屏。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const OUT := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-122-more-units.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc122 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.4).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc122 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc122 capture: no MatchController")
		quit(1)
		return
	controller.state.gold = 400
	controller.state.wood = 200
	controller.state.age = MatchState.Age.FEUDAL
	controller.state_changed.emit()
	await process_frame
	# 展示五种兵种同屏 + 金矿
	var placements: Array = [
		[EntityDef.Kind.SPEARMAN, Vector2i(0, 1)],
		[EntityDef.Kind.ARCHER, Vector2i(1, 1)],
		[EntityDef.Kind.MAN_AT_ARMS, Vector2i(2, 1)],
		[EntityDef.Kind.HORSEMAN, Vector2i(3, 1)],
		[EntityDef.Kind.BATTERING_RAM, Vector2i(4, 1)],
		[EntityDef.Kind.ARCHER, Vector2i(0, 2)],
		[EntityDef.Kind.SPEARMAN, Vector2i(1, 2)],
		[EntityDef.Kind.GOLD_MINE, Vector2i(2, 2)],
		[EntityDef.Kind.HORSEMAN, Vector2i(3, 2)],
		[EntityDef.Kind.MAN_AT_ARMS, Vector2i(4, 2)],
		[EntityDef.Kind.ARROW_TOWER, Vector2i(2, 3)],
	]
	for item in placements:
		controller.select_build(item[0])
		controller.try_place_at(item[1])
	await process_frame
	await create_timer(0.35).timeout
	if not _save_shot(OUT):
		quit(1)
		return
	var kinds := {}
	for entity in controller.state.living_of_faction(MatchState.Faction.PLAYER):
		var key := str(entity.def.kind)
		kinds[key] = int(kinds.get(key, 0)) + 1
	print("PC122_UNITS_OK %s kinds=%s pop=%d age=%s" % [OUT, kinds, controller.state.population, controller.state.age_label()])
	quit(0)


func _save_shot(path: String) -> bool:
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc122 capture: no image for %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc122 capture: save failed %s for %s" % [save_err, path])
		return false
	return true
