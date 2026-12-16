extends SceneTree
## GUI 截图：PC-138 军事建筑招募 + 村民派工。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const OUT := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-138-squads-villagers.png"
const OUT_FARM := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-138-villager-assign.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc138 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc138 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc138 capture: no MatchController")
		quit(1)
		return
	controller.state.food = 400
	controller.state.gold = 400
	controller.state.wood = 400
	controller.state.age = MatchState.Age.FEUDAL
	controller.state.round_index = 1
	controller.state.last_income_note = ""
	controller.state.phase = MatchState.Phase.ECONOMY
	controller.state.idle_villagers = 3
	controller.state.population = controller.state.villager_total()
	controller.state_changed.emit()
	await process_frame
	controller.select_build(EntityDef.Kind.BARRACKS)
	if not controller.try_place_at(Vector2i(0, 1)):
		push_error("pc138 capture: place barracks failed")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.FARM)
	if not controller.try_place_at(Vector2i(1, 0)):
		push_error("pc138 capture: place farm failed")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.LUMBER_CAMP)
	if not controller.try_place_at(Vector2i(3, 0)):
		push_error("pc138 capture: place lumber failed")
		quit(1)
		return
	## 选中兵营：招募 2 矛 + 升级甲胄 + 招 1 甲胄。
	if not controller.select_building_at(Vector2i(0, 1)):
		push_error("pc138 capture: select barracks failed")
		quit(1)
		return
	if not controller.try_recruit_unit(EntityDef.Kind.SPEARMAN):
		push_error("pc138 capture: recruit spear 1 failed")
		quit(1)
		return
	var barracks_cd = controller.state.entity_at(Vector2i(0, 1))
	if barracks_cd != null:
		barracks_cd.produce_cooldown = 0.0
	if not controller.try_recruit_unit(EntityDef.Kind.SPEARMAN):
		push_error("pc138 capture: recruit spear 2 failed")
		quit(1)
		return
	if not controller.try_upgrade_selected_building():
		push_error("pc138 capture: upgrade maa failed")
		quit(1)
		return
	barracks_cd = controller.state.entity_at(Vector2i(0, 1))
	if barracks_cd != null:
		barracks_cd.produce_cooldown = 0.0
	if not controller.try_recruit_unit(EntityDef.Kind.MAN_AT_ARMS):
		push_error("pc138 capture: recruit maa failed")
		quit(1)
		return
	## 派工：农田×2、伐木×1。
	if not controller.select_building_at(Vector2i(1, 0)):
		push_error("pc138 capture: select farm failed")
		quit(1)
		return
	if not controller.try_assign_villager() or not controller.try_assign_villager():
		push_error("pc138 capture: assign farm villagers failed")
		quit(1)
		return
	if not controller.select_building_at(Vector2i(3, 0)):
		push_error("pc138 capture: select lumber failed")
		quit(1)
		return
	if not controller.try_assign_villager():
		push_error("pc138 capture: assign lumber villager failed")
		quit(1)
		return
	## 回到兵营管理条，便于主图展示招募 UI。
	if not controller.select_building_at(Vector2i(0, 1)):
		push_error("pc138 capture: reselect barracks failed")
		quit(1)
		return
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.4).timeout
	if not _save_shot(OUT):
		quit(1)
		return
	## 分图：农田派工态。
	if not controller.select_building_at(Vector2i(1, 0)):
		push_error("pc138 capture: farm reselect failed")
		quit(1)
		return
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.25).timeout
	if not _save_shot(OUT_FARM):
		quit(1)
		return
	var spears: int = controller.state.count_kind(
		EntityDef.Kind.SPEARMAN, MatchState.Faction.PLAYER, true
	)
	var maa: int = controller.state.count_kind(
		EntityDef.Kind.MAN_AT_ARMS, MatchState.Faction.PLAYER, true
	)
	var farm = controller.state.entity_at(Vector2i(1, 0))
	var lumber = controller.state.entity_at(Vector2i(3, 0))
	if spears != 2 or maa != 1:
		push_error("pc138 capture: roster spawn want 2 spears+1 maa got %d/%d" % [spears, maa])
		quit(1)
		return
	if farm == null or int(farm.assigned_villagers) != 2:
		push_error("pc138 capture: farm villagers want 2")
		quit(1)
		return
	if lumber == null or int(lumber.assigned_villagers) != 1:
		push_error("pc138 capture: lumber villagers want 1")
		quit(1)
		return
	if int(controller.state.idle_villagers) != 0:
		push_error("pc138 capture: idle villagers want 0 got %d" % controller.state.idle_villagers)
		quit(1)
		return
	print(
		"PC138_OK main=%s farm=%s spears=%d maa=%d farm_v=%d lumber_v=%d idle=%d"
		% [
			OUT,
			OUT_FARM,
			spears,
			maa,
			farm.assigned_villagers,
			lumber.assigned_villagers,
			controller.state.idle_villagers,
		]
	)
	quit(0)


func _save_shot(path: String) -> bool:
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc138 capture: no image for %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc138 capture: save failed %s for %s" % [save_err, path])
		return false
	return true
