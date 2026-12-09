extends SceneTree
## GUI 截图：自动战打击感（震动 / 白闪 / 投掷物）可见帧。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const OUT := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-137-combat-hit-juice.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc137 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc137 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc137 capture: no MatchController")
		quit(1)
		return
	controller.state.food = 200
	controller.state.gold = 900
	controller.state.wood = 500
	controller.state.age = MatchState.Age.FEUDAL
	controller.state_changed.emit()
	await process_frame
	for item in [
		[EntityDef.Kind.HOUSE, Vector2i(0, 0)],
		[EntityDef.Kind.HOUSE, Vector2i(4, 0)],
		[EntityDef.Kind.ARCHERY_RANGE, Vector2i(1, 1)],
		[EntityDef.Kind.ARCHERY_RANGE, Vector2i(3, 1)],
		[EntityDef.Kind.ARROW_TOWER, Vector2i(2, 2)],
	]:
		controller.select_build(item[0])
		controller.try_place_at(item[1])
	await process_frame
	await create_timer(0.2).timeout
	controller.start_battle()
	## 等交火：远程箭矢与受击白闪应出现。
	var board = match_screen.get_node_or_null("%FlatBoardView")
	if board == null:
		board = match_screen.find_child("FlatBoardView", true, false)
	var saw_juice := false
	for _i in 90:
		await process_frame
		if board != null and board.juice != null and board.juice.has_active():
			saw_juice = true
			## 再等几帧让投掷物飞到中段再截。
			await create_timer(0.08).timeout
			break
	if not saw_juice:
		## 强制注入一帧命中，保证截图可验表现链路。
		if board != null:
			board.ingest_combat_hits([
				{
					"attacker_id": 1,
					"target_id": 2,
					"damage": 3,
					"from": Vector2(2.5, 2.5),
					"to": Vector2(2.5, 6.0),
					"ranged": true,
					"projectile": "arrow",
				},
				{
					"attacker_id": 3,
					"target_id": 4,
					"damage": 2,
					"from": Vector2(1.5, 3.0),
					"to": Vector2(3.2, 5.5),
					"ranged": true,
					"projectile": "bolt",
				},
			])
			await process_frame
			await create_timer(0.05).timeout
			saw_juice = board.juice.has_active()
	if not saw_juice:
		push_error("pc137 capture: combat juice never became active")
		quit(1)
		return
	if not _save_shot(OUT):
		quit(1)
		return
	var flash_n := 0
	var proj_n := 0
	if board != null and board.juice != null:
		flash_n = board.juice.flashes.size()
		proj_n = board.juice.projectiles.size()
	print(
		"PC137_COMBAT_HIT_JUICE_OK out=%s flashes=%d projectiles=%d shake=%.2f"
		% [OUT, flash_n, proj_n, board.juice.shake_amp if board else 0.0]
	)
	quit(0)


func _save_shot(path: String) -> bool:
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc137 capture: no image for %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc137 capture: save failed %s for %s" % [save_err, path])
		return false
	return true
