extends SceneTree
## GUI 截图：PC-148 经济自动收获 + 军事自动出兵。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const OUT := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-148-auto-build-production.png"
const OUT_COPY := "/agent/repos/Project_Civilization/.artifacts/pc-148-auto-build-production.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc148 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc148 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc148 capture: no MatchController")
		quit(1)
		return
	controller.state.food = 220
	controller.state.gold = 80
	controller.state.wood = 200
	controller.state.age = MatchState.Age.DARK
	controller.state.round_index = 1
	controller.state.last_income_note = "自动收获·自动出兵"
	controller.state.phase = MatchState.Phase.ECONOMY
	controller.state.idle_villagers = 1
	controller.state.population = controller.state.villager_total()
	controller.state_changed.emit()
	await process_frame
	controller.select_build(EntityDef.Kind.FARM)
	if not controller.try_place_at(Vector2i(1, 0)):
		push_error("pc148 capture: place farm failed")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.LUMBER_CAMP)
	if not controller.try_place_at(Vector2i(3, 0)):
		push_error("pc148 capture: place lumber failed")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.BARRACKS)
	if not controller.try_place_at(Vector2i(0, 1)):
		push_error("pc148 capture: place barracks failed")
		quit(1)
		return
	if not controller.player_has_economy_and_military():
		push_error("pc148 capture: economy+military gate should be open")
		quit(1)
		return
	## 快进若干自动出兵节拍（约 1.25s/次）。
	for _i in 5:
		controller._tick_auto_production(controller.AUTO_PRODUCE_INTERVAL)
		await process_frame
	controller.select_building_at(Vector2i(0, 1))
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.4).timeout
	var spears = int(controller.state.count_kind(EntityDef.Kind.SPEARMAN, MatchState.Faction.PLAYER, true))
	if spears < 3:
		push_error("pc148 capture: want >=3 spears from auto produce got %d" % spears)
		quit(1)
		return
	var farm = controller.state.entity_at(Vector2i(1, 0))
	if farm == null or farm.def == null or not ContentCatalog.is_economy_building(farm.def.kind):
		push_error("pc148 capture: farm missing")
		quit(1)
		return
	var barracks = controller.state.entity_at(Vector2i(0, 1))
	if barracks == null or int(barracks.roster.size()) < 3:
		push_error("pc148 capture: barracks roster want >=3 got %s" % str(barracks))
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute("/agent/repos/Project_Civilization/.artifacts")
	var img = match_screen.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc148 capture: no viewport image")
		quit(1)
		return
	var save_err = img.save_png(OUT)
	if save_err != OK:
		push_error("pc148 capture: save media failed %s" % save_err)
		quit(1)
		return
	img.save_png(OUT_COPY)
	print(
		"PC148_AUTO_OK path=%s spears=%d roster=%d food=%d wood=%d gate=%s"
		% [
			OUT,
			spears,
			int(barracks.roster.size()),
			int(controller.state.food),
			int(controller.state.wood),
			str(controller.player_has_economy_and_military()),
		]
	)
	quit(0)
