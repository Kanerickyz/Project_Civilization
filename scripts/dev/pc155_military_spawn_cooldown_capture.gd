extends SceneTree
## GUI 截图：PC-155 军事建筑产兵冷却——连招被挡，冷却后再出第二兵。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const OUT_COOLING := MEDIA + "/pc-155-military-spawn-cooldown.png"
const OUT_AFTER := MEDIA + "/pc-155-military-spawn-after-cd.png"
const ARTIFACTS := "/agent/repos/Project_Civilization/.artifacts"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc155 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc155 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc155 capture: no MatchController")
		quit(1)
		return
	controller.state.food = 220
	controller.state.gold = 80
	controller.state.wood = 200
	controller.state.age = MatchState.Age.DARK
	controller.state.round_index = 1
	controller.state.last_income_note = "产兵冷却"
	controller.state.phase = MatchState.Phase.ECONOMY
	controller.state.idle_villagers = 1
	controller.state.population = controller.state.villager_total()
	controller.state_changed.emit()
	await process_frame
	controller.select_build(EntityDef.Kind.FARM)
	if not controller.try_place_at(Vector2i(1, 0)):
		push_error("pc155 capture: place farm failed")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.BARRACKS)
	if not controller.try_place_at(Vector2i(0, 1)):
		push_error("pc155 capture: place barracks failed")
		quit(1)
		return
	if not controller.select_building_at(Vector2i(0, 1)):
		push_error("pc155 capture: select barracks failed")
		quit(1)
		return
	## 第一发立即成功，进入冷却。
	if not controller.try_recruit_unit(EntityDef.Kind.SPEARMAN):
		push_error("pc155 capture: first spear failed")
		quit(1)
		return
	var barracks = controller.state.entity_at(Vector2i(0, 1))
	if barracks == null or barracks.produce_cooldown <= 0.0:
		push_error("pc155 capture: expect produce_cooldown after first recruit")
		quit(1)
		return
	## 冷却中第二发必须失败——证明不能瞬间刷满。
	if controller.try_recruit_unit(EntityDef.Kind.SPEARMAN):
		push_error("pc155 capture: second spear must fail while cooling")
		quit(1)
		return
	var spears_cooling: int = int(
		controller.state.count_kind(EntityDef.Kind.SPEARMAN, MatchState.Faction.PLAYER, true)
	)
	if spears_cooling != 1 or int(barracks.roster.size()) != 1:
		push_error(
			"pc155 capture: while cooling want 1 spear/roster got spears=%d roster=%d"
			% [spears_cooling, int(barracks.roster.size())]
		)
		quit(1)
		return
	controller.state.last_income_note = "产兵冷却中·花名册1"
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.35).timeout
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)
	var img = match_screen.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc155 capture: no viewport image (cooling)")
		quit(1)
		return
	var save_err = img.save_png(OUT_COOLING)
	if save_err != OK:
		push_error("pc155 capture: save cooling media failed %s" % save_err)
		quit(1)
		return
	img.save_png(ARTIFACTS + "/pc-155-military-spawn-cooldown.png")
	## 走完冷却后再招第二兵。
	controller._tick_military_produce_cooldowns(controller.MILITARY_UNIT_PRODUCE_COOLDOWN)
	if barracks.produce_cooldown > 0.0:
		push_error("pc155 capture: cooldown should be cleared")
		quit(1)
		return
	if not controller.try_recruit_unit(EntityDef.Kind.SPEARMAN):
		push_error("pc155 capture: spear after CD failed")
		quit(1)
		return
	var spears_after: int = int(
		controller.state.count_kind(EntityDef.Kind.SPEARMAN, MatchState.Faction.PLAYER, true)
	)
	if spears_after != 2 or int(barracks.roster.size()) != 2:
		push_error(
			"pc155 capture: after CD want 2 spears/roster got spears=%d roster=%d"
			% [spears_after, int(barracks.roster.size())]
		)
		quit(1)
		return
	controller.select_building_at(Vector2i(0, 1))
	controller.state.last_income_note = "冷却结束·花名册2"
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.35).timeout
	img = match_screen.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc155 capture: no viewport image (after)")
		quit(1)
		return
	save_err = img.save_png(OUT_AFTER)
	if save_err != OK:
		push_error("pc155 capture: save after media failed %s" % save_err)
		quit(1)
		return
	img.save_png(ARTIFACTS + "/pc-155-military-spawn-after-cd.png")
	print(
		"PC155_COOLDOWN_OK cooling=%s after=%s spears=%d roster=%d cd=%.2f"
		% [
			OUT_COOLING,
			OUT_AFTER,
			spears_after,
			int(barracks.roster.size()),
			float(barracks.produce_cooldown),
		]
	)
	quit(0)
