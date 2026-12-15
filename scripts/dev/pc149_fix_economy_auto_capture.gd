extends SceneTree
## GUI 截图：PC-149 经济建筑经营阶段自动收获（#159 漏路径）。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const OUT := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-149-fix-economy-auto.png"
const OUT_COPY := "/agent/repos/Project_Civilization/.artifacts/pc-149-fix-economy-auto.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc149 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc149 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc149 capture: no MatchController")
		quit(1)
		return
	controller.state.food = 100
	controller.state.gold = 80
	controller.state.wood = 120
	controller.state.age = MatchState.Age.DARK
	controller.state.round_index = 1
	controller.state.phase = MatchState.Phase.ECONOMY
	controller.state.idle_villagers = 1
	controller.state.population = controller.state.villager_total()
	controller.state_changed.emit()
	await process_frame
	controller.select_build(EntityDef.Kind.FARM)
	if not controller.try_place_at(Vector2i(1, 0)):
		push_error("pc149 capture: place farm failed")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.LUMBER_CAMP)
	if not controller.try_place_at(Vector2i(3, 0)):
		push_error("pc149 capture: place lumber failed")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.MILL)
	if not controller.try_place_at(Vector2i(0, 1)):
		push_error("pc149 capture: place mill failed")
		quit(1)
		return
	var food_before := int(controller.state.food)
	var wood_before := int(controller.state.wood)
	## 快进自动收获节拍（约 1.25s/次）；仅经济建筑、无军事。
	for _i in 4:
		controller._tick_auto_production(controller.AUTO_PRODUCE_INTERVAL)
		await process_frame
	controller.select_building_at(Vector2i(1, 0))
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.4).timeout
	var food_after := int(controller.state.food)
	var wood_after := int(controller.state.wood)
	## 农田+5、磨坊+8 → 食+13/拍；伐木+30 → 木+30/拍；4 拍。
	var expect_food := food_before + 13 * 4
	var expect_wood := wood_before + 30 * 4
	if food_after != expect_food:
		push_error("pc149 capture: food want %d got %d" % [expect_food, food_after])
		quit(1)
		return
	if wood_after != expect_wood:
		push_error("pc149 capture: wood want %d got %d" % [expect_wood, wood_after])
		quit(1)
		return
	if not str(controller.state.last_income_note).begins_with("自动收获"):
		push_error("pc149 capture: last_income_note want 自动收获 got %s" % controller.state.last_income_note)
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute("/agent/repos/Project_Civilization/.artifacts")
	var img = match_screen.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc149 capture: no viewport image")
		quit(1)
		return
	var save_err = img.save_png(OUT)
	if save_err != OK:
		push_error("pc149 capture: save media failed %s" % save_err)
		quit(1)
		return
	img.save_png(OUT_COPY)
	print(
		"PC149_ECONOMY_OK path=%s food=%d→%d wood=%d→%d note=%s"
		% [OUT, food_before, food_after, wood_before, wood_after, controller.state.last_income_note]
	)
	quit(0)
