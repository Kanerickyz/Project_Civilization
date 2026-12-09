extends SceneTree
## GUI 截图：单位不占格展开小队 + 削弱后敌军规模。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const OUT_SQUADS := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-128-units-free-squads.png"
const OUT_ENEMY := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-128-weaker-enemy.png"
const OUT_BATTLE := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-128-battle-clash.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc128 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc128 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc128 capture: no MatchController")
		quit(1)
		return
	controller.state.gold = 900
	controller.state.wood = 500
	controller.state.age = MatchState.Age.FEUDAL
	controller.state_changed.emit()
	await process_frame
	## 房屋抬人口，再放两座军事建筑：小队应环绕建筑且不挡后续空格建房。
	for item in [
		[EntityDef.Kind.HOUSE, Vector2i(0, 0)],
		[EntityDef.Kind.HOUSE, Vector2i(4, 0)],
		[EntityDef.Kind.BARRACKS, Vector2i(1, 1)],
		[EntityDef.Kind.ARCHERY_RANGE, Vector2i(3, 1)],
	]:
		controller.select_build(item[0])
		controller.try_place_at(item[1])
	## 同格邻区再塞经济建筑，证明单位未占格。
	controller.select_build(EntityDef.Kind.GOLD_MINE)
	controller.try_place_at(Vector2i(2, 2))
	controller.select_build(EntityDef.Kind.LUMBER_CAMP)
	controller.try_place_at(Vector2i(0, 2))
	await process_frame
	await create_timer(0.3).timeout
	if not _save_shot(OUT_SQUADS):
		quit(1)
		return
	var unit_in_occ: int = 0
	for cell in controller.state.occupancy.keys():
		var ent = controller.state.get_entity(int(controller.state.occupancy[cell]))
		if ent != null and not MatchState.claims_cell(ent.def):
			unit_in_occ += 1
	controller.start_battle()
	await process_frame
	await create_timer(0.25).timeout
	if not _save_shot(OUT_ENEMY):
		quit(1)
		return
	## 推进数秒以展示连续交锋。
	for _i in 18:
		await process_frame
	await create_timer(0.55).timeout
	if not _save_shot(OUT_BATTLE):
		quit(1)
		return
	var raiders: int = int(controller.state.count_living_raiders())
	var buildings: int = 0
	var units: int = 0
	for entity in controller.state.living_of_faction(MatchState.Faction.PLAYER):
		if entity.def.is_building:
			buildings += 1
		elif entity.def.move_speed > 0.0:
			units += 1
	print(
		"PC128_UNITS_FREE_OK squads=%s enemy=%s battle=%s buildings=%d units=%d raiders=%d unit_occ_leaks=%d pop=%d/%d"
		% [
			OUT_SQUADS,
			OUT_ENEMY,
			OUT_BATTLE,
			buildings,
			units,
			raiders,
			unit_in_occ,
			int(controller.state.population),
			int(controller.state.population_cap()),
		]
	)
	if unit_in_occ != 0:
		push_error("pc128 capture: occupancy leaked mobile units")
		quit(1)
		return
	quit(0)


func _save_shot(path: String) -> bool:
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc128 capture: no image for %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc128 capture: save failed %s for %s" % [save_err, path])
		return false
	return true
