extends SceneTree
## GUI 截图：PC-160 历史加压契约已改为中间档；难 0 可守，难 2 略密仍单次 1（难 4+ 另见 PC-166）。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/agent/repos/Project_Civilization/.artifacts"
const OUT_EARLY := MEDIA + "/pc-160-node1-defendable.png"
const OUT_LATE := MEDIA + "/pc-160-diff2-spawn-pressure.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc160 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc160 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc160 capture: no MatchController")
		quit(1)
		return
	var st = controller.state
	if st.phase != MatchState.Phase.BATTLE:
		push_error("pc160 capture: expected BATTLE on enter, got %s" % st.phase)
		quit(1)
		return
	## 契约：难 0 基线；难 2 中间档（间隔略收、单次 1、编制略大）。
	if AutoCombat.is_late_spawn_pressure(st.difficulty) or AutoCombat.is_mid_spawn_pressure(st.difficulty):
		push_error("pc160 capture: standalone match should start at difficulty 0")
		quit(1)
		return
	var early_iv := float(AutoCombat.enemy_spawn_interval(0))
	var mid_iv := float(AutoCombat.enemy_spawn_interval(2))
	if not (mid_iv < early_iv):
		push_error("pc160 capture: mid interval must be shorter than early")
		quit(1)
		return
	if int(AutoCombat.enemy_spawn_batch(2)) != 1:
		push_error("pc160 capture: mid batch must be 1")
		quit(1)
		return
	if int(AutoCombat.wave_army_count(2)) <= int(AutoCombat.wave_army_count(0)):
		push_error("pc160 capture: diff2 wave count must exceed early")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.FARM)
	if not controller.try_place_at(Vector2i(0, 1)):
		push_error("pc160 capture: place farm failed")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.BARRACKS)
	if not controller.try_place_at(Vector2i(1, 1)):
		push_error("pc160 capture: place barracks failed")
		quit(1)
		return
	## 难 0：3 拍 → 3 兵（单次 1）。
	for _i in 3:
		AutoCombat.tick_enemy_spawns(st, early_iv)
	var early_live := int(st.count_living_raiders())
	if early_live != 3:
		push_error("pc160 capture: early want 3 enemies got %d" % early_live)
		quit(1)
		return
	st.last_income_note = "难0·间隔%.2fs·单次1·场上%d" % [early_iv, early_live]
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.2).timeout
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)
	DirAccess.make_dir_recursive_absolute(MEDIA)
	var img_early: Image = match_screen.get_viewport().get_texture().get_image()
	img_early.save_png(OUT_EARLY)
	img_early.save_png(ARTIFACTS + "/pc-160-node1-defendable.png")
	## 切换到难 2 编制并验证中间档节奏（不再单次 2）。
	st.difficulty = 2
	AutoCombat.prepare_enemy_spawn_queue(st)
	for ent in st.entities:
		if ent != null and ent.alive and ent.faction == MatchState.Faction.ENEMY and not ent.def.is_building:
			ent.alive = false
	st.remove_dead_from_occupancy()
	## 难 2：3 拍 × 单次 1 → 3 兵。
	for _j in 3:
		AutoCombat.tick_enemy_spawns(st, mid_iv)
	var mid_live := int(st.count_living_raiders())
	if mid_live != 3:
		push_error("pc160 capture: mid want 3 enemies got %d" % mid_live)
		quit(1)
		return
	st.last_income_note = "难2中间档·间隔%.2fs·单次1·场上%d/编制%d" % [
		mid_iv,
		mid_live,
		int(st.enemy_spawn_total),
	]
	controller.state_changed.emit()
	await process_frame
	await process_frame
	var img_late: Image = match_screen.get_viewport().get_texture().get_image()
	img_late.save_png(OUT_LATE)
	img_late.save_png(ARTIFACTS + "/pc-160-diff2-spawn-pressure.png")
	print(
		"PC160_OK early_iv=%.3f mid_iv=%.3f early_live=%d mid_live=%d wave0=%d wave2=%d early=%s late=%s"
		% [
			early_iv,
			mid_iv,
			early_live,
			mid_live,
			int(AutoCombat.wave_army_count(0)),
			int(AutoCombat.wave_army_count(2)),
			OUT_EARLY,
			OUT_LATE,
		]
	)
	quit(0)
