extends SceneTree
## GUI 截图：敌军数量翻倍、掠夺者伤害减半后的开战部署。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const OUT := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-132-enemy-double-half-dmg.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc132 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc132 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc132 capture: no MatchController")
		quit(1)
		return
	controller.state.gold = 900
	controller.state.wood = 500
	controller.state.age = MatchState.Age.FEUDAL
	controller.state_changed.emit()
	await process_frame
	for item in [
		[EntityDef.Kind.HOUSE, Vector2i(0, 0)],
		[EntityDef.Kind.HOUSE, Vector2i(4, 0)],
		[EntityDef.Kind.BARRACKS, Vector2i(1, 1)],
		[EntityDef.Kind.ARCHERY_RANGE, Vector2i(3, 1)],
	]:
		controller.select_build(item[0])
		controller.try_place_at(item[1])
	await process_frame
	await create_timer(0.25).timeout
	controller.start_battle()
	await process_frame
	await create_timer(0.3).timeout
	var raiders: int = int(controller.state.count_living_raiders())
	var atk: int = int(ContentCatalog.raider().attack)
	if raiders < 6:
		push_error("pc132 capture: expected denser enemy army, got %d raiders" % raiders)
		quit(1)
		return
	## PC-140：掠夺者对齐 AOE4 desert-raider 比例（攻 6）；编制仍为加倍。
	if atk != 6:
		push_error("pc132 capture: expected raider attack 6 (AOE4 ratio), got %d" % atk)
		quit(1)
		return
	if not _save_shot(OUT):
		quit(1)
		return
	print("PC132_ENEMY_DOUBLE_HALF_DMG_OK out=%s raiders=%d atk=%d" % [OUT, raiders, atk])
	quit(0)


func _save_shot(path: String) -> bool:
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc132 capture: no image for %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc132 capture: save failed %s for %s" % [save_err, path])
		return false
	return true
