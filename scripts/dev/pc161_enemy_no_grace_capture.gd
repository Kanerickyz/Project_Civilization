extends SceneTree
## GUI 截图：PC-161 敌军无开局宽限，进关即按间隔刷。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/agent/repos/Project_Civilization/.artifacts"
const OUT_EARLY := MEDIA + "/pc-161-enemy-no-grace-early.png"
const OUT_MID := MEDIA + "/pc-161-enemy-no-grace-mid.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc161 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc161 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc161 capture: no MatchController")
		quit(1)
		return
	var st = controller.state
	if st.phase != MatchState.Phase.BATTLE:
		push_error("pc161 capture: expected BATTLE on enter, got %s" % st.phase)
		quit(1)
		return
	if not is_equal_approx(float(AutoCombat.ENEMY_SPAWN_GRACE), 0.0):
		push_error(
			"pc161 capture: ENEMY_SPAWN_GRACE must be 0, got %.2f" % float(AutoCombat.ENEMY_SPAWN_GRACE)
		)
		quit(1)
		return
	var enemy_iv := float(AutoCombat.enemy_spawn_interval(st.difficulty))
	var living0 := int(st.count_living_raiders())
	var queued0 := int(st.enemy_spawn_remaining())
	if living0 != 0:
		push_error("pc161 capture: early field should be empty, got %d" % living0)
		quit(1)
		return
	if queued0 <= 0:
		push_error("pc161 capture: expected queued enemies on enter")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.FARM)
	if not controller.try_place_at(Vector2i(0, 1)):
		push_error("pc161 capture: place farm failed")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.BARRACKS)
	if not controller.try_place_at(Vector2i(1, 1)):
		push_error("pc161 capture: place barracks failed")
		quit(1)
		return
	st.last_income_note = "无宽限·间隔 %.2fs" % enemy_iv
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.25).timeout
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)
	DirAccess.make_dir_recursive_absolute(MEDIA)
	var img_early: Image = match_screen.get_viewport().get_texture().get_image()
	img_early.save_png(OUT_EARLY)
	img_early.save_png(ARTIFACTS + "/pc-161-enemy-no-grace-early.png")
	## 无 5s 宽限：仅推进约 1 拍间隔即应出现敌军（远少于满编）。
	var total := int(st.enemy_spawn_total)
	for _i in 3:
		AutoCombat.tick_enemy_spawns(st, enemy_iv)
	var living_mid := int(st.count_living_raiders())
	var expect_batch := int(AutoCombat.enemy_spawn_batch(st.difficulty))
	var expect_mid := expect_batch * 3
	if living_mid != expect_mid:
		push_error("pc161 capture: mid want %d enemies got %d" % [expect_mid, living_mid])
		quit(1)
		return
	if living_mid >= total:
		push_error("pc161 capture: mid should not dump full army (%d/%d)" % [living_mid, total])
		quit(1)
		return
	if st.enemy_army_spawned():
		push_error("pc161 capture: mid must not mark army complete")
		quit(1)
		return
	st.last_income_note = "首拍即刷·已出%d/%d" % [living_mid, total]
	controller.state_changed.emit()
	await process_frame
	await process_frame
	var img_mid: Image = match_screen.get_viewport().get_texture().get_image()
	img_mid.save_png(OUT_MID)
	img_mid.save_png(ARTIFACTS + "/pc-161-enemy-no-grace-mid.png")
	print(
		"PC161_OK grace=%.1f interval=%.3f early_q=%d mid_live=%d/%d early=%s mid=%s"
		% [
			float(AutoCombat.ENEMY_SPAWN_GRACE),
			enemy_iv,
			queued0,
			living_mid,
			total,
			OUT_EARLY,
			OUT_MID,
		]
	)
	quit(0)
