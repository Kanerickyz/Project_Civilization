extends SceneTree
## GUI 截图：AOE4 建筑栏 + 军事建筑绑兵小队同屏。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const OUT_ROSTER := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-126-building-roster.png"
const OUT_BOARD := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-126-buildings-board.png"
const OUT_SQUAD := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-126-building-squads.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc126 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.4).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc126 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc126 capture: no MatchController")
		quit(1)
		return
	controller.state.gold = 900
	controller.state.wood = 500
	controller.state.age = MatchState.Age.FEUDAL
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.25).timeout
	if not _save_shot(OUT_ROSTER):
		quit(1)
		return
	## 房屋抬人口上限，再放军事建筑展开小队。
	var placements: Array = [
		[EntityDef.Kind.HOUSE, Vector2i(0, 0)],
		[EntityDef.Kind.HOUSE, Vector2i(1, 0)],
		[EntityDef.Kind.BARRACKS, Vector2i(0, 1)],
		[EntityDef.Kind.ARCHERY_RANGE, Vector2i(3, 1)],
		[EntityDef.Kind.STABLE, Vector2i(0, 3)],
		[EntityDef.Kind.SIEGE_WORKSHOP, Vector2i(3, 3)],
	]
	for item in placements:
		controller.select_build(item[0])
		controller.try_place_at(item[1])
	await process_frame
	await create_timer(0.35).timeout
	if not _save_shot(OUT_SQUAD):
		quit(1)
		return
	## 经济/防御建筑同屏（不刷额外小队占满格）
	controller.state.gold = 900
	controller.state.wood = 500
	for item in [
		[EntityDef.Kind.MILL, Vector2i(4, 0)],
		[EntityDef.Kind.LUMBER_CAMP, Vector2i(4, 1)],
		[EntityDef.Kind.GOLD_MINE, Vector2i(4, 2)],
		[EntityDef.Kind.ARROW_TOWER, Vector2i(2, 0)],
		[EntityDef.Kind.KEEP, Vector2i(2, 2)],
	]:
		controller.select_build(item[0])
		controller.try_place_at(item[1])
	await process_frame
	await create_timer(0.3).timeout
	if not _save_shot(OUT_BOARD):
		quit(1)
		return
	var building_n := 0
	var unit_n := 0
	var kinds := {}
	for entity in controller.state.living_of_faction(MatchState.Faction.PLAYER):
		if entity.def.is_building:
			building_n += 1
		elif entity.def.move_speed > 0.0:
			unit_n += 1
		var key := str(entity.def.display_name)
		kinds[key] = int(kinds.get(key, 0)) + 1
	print(
		"PC126_BUILDINGS_OK roster=%s squads=%s board=%s buildings=%d units=%d kinds=%s pop=%d/%d age=%s"
		% [
			OUT_ROSTER,
			OUT_SQUAD,
			OUT_BOARD,
			building_n,
			unit_n,
			kinds,
			controller.state.population,
			controller.state.population_cap(),
			controller.state.age_label(),
		]
	)
	quit(0)


func _save_shot(path: String) -> bool:
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc126 capture: no image for %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc126 capture: save failed %s for %s" % [save_err, path])
		return false
	return true
