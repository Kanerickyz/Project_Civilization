extends SceneTree
## GUI 截图：PC-156 敌军刷兵间隔对齐军事产兵 CD（1.25s）。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/agent/repos/Project_Civilization/.artifacts"
const OUT_EARLY := MEDIA + "/pc-156-enemy-spawn-pace-early.png"
const OUT_MID := MEDIA + "/pc-156-enemy-spawn-pace-mid.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc156 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc156 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc156 capture: no MatchController")
		quit(1)
		return
	var st = controller.state
	if st.phase != MatchState.Phase.BATTLE:
		push_error("pc156 capture: expected BATTLE on enter, got %s" % st.phase)
		quit(1)
		return
	## 对齐常量：敌方间隔须等于军事产兵 CD。
	var player_cd := float(controller.MILITARY_UNIT_PRODUCE_COOLDOWN)
	var enemy_iv := float(AutoCombat.ENEMY_SPAWN_INTERVAL)
	if not is_equal_approx(enemy_iv, player_cd):
		push_error(
			"pc156 capture: ENEMY_SPAWN_INTERVAL %.3f != MILITARY_UNIT_PRODUCE_COOLDOWN %.3f"
			% [enemy_iv, player_cd]
		)
		quit(1)
		return
	if not is_equal_approx(enemy_iv, 1.25):
		push_error("pc156 capture: expect interval 1.25 got %.3f" % enemy_iv)
		quit(1)
		return
	var living0 := int(st.count_living_raiders())
	var queued0 := int(st.enemy_spawn_remaining())
	if living0 != 0:
		push_error("pc156 capture: early field should be empty, got %d" % living0)
		quit(1)
		return
	if queued0 <= 0:
		push_error("pc156 capture: expected queued enemies on enter")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.FARM)
	if not controller.try_place_at(Vector2i(0, 1)):
		push_error("pc156 capture: place farm failed")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.BARRACKS)
	if not controller.try_place_at(Vector2i(1, 1)):
		push_error("pc156 capture: place barracks failed")
		quit(1)
		return
	st.last_income_note = "敌军间隔 %.2fs·对齐产兵CD" % enemy_iv
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.25).timeout
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)
	DirAccess.make_dir_recursive_absolute(MEDIA)
	var img_early: Image = match_screen.get_viewport().get_texture().get_image()
	img_early.save_png(OUT_EARLY)
	img_early.save_png(ARTIFACTS + "/pc-156-enemy-spawn-pace-early.png")
	## 宽限后按 1.25s 刷出约 3 兵（仍远少于满编）。
	var total := int(st.enemy_spawn_total)
	AutoCombat.tick_enemy_spawns(st, AutoCombat.ENEMY_SPAWN_GRACE)
	for _i in 3:
		AutoCombat.tick_enemy_spawns(st, AutoCombat.ENEMY_SPAWN_INTERVAL)
	st.last_income_note = "刷出3兵·间隔%.2fs" % enemy_iv
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.35).timeout
	var living_mid := int(st.count_living_raiders())
	if living_mid != 3:
		push_error("pc156 capture: mid want 3 enemies got %d" % living_mid)
		quit(1)
		return
	if living_mid >= total:
		push_error("pc156 capture: mid should not dump full army (%d/%d)" % [living_mid, total])
		quit(1)
		return
	if st.enemy_army_spawned():
		push_error("pc156 capture: mid must not mark army complete")
		quit(1)
		return
	var img_mid: Image = match_screen.get_viewport().get_texture().get_image()
	img_mid.save_png(OUT_MID)
	img_mid.save_png(ARTIFACTS + "/pc-156-enemy-spawn-pace-mid.png")
	print(
		"PC156_OK interval=%.2f grace=%.1f early_q=%d mid_live=%d/%d early=%s mid=%s"
		% [
			enemy_iv,
			float(AutoCombat.ENEMY_SPAWN_GRACE),
			queued0,
			living_mid,
			total,
			OUT_EARLY,
			OUT_MID,
		]
	)
	quit(0)
