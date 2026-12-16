extends SceneTree
## GUI 截图：PC-163 削弱难 2–3（中间档）；难 0 基线；难 4+ 后期档（单次 1，见 PC-166）。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/agent/repos/Project_Civilization/.artifacts"
const OUT_EARLY := MEDIA + "/pc-163-diff0-baseline.png"
const OUT_MID := MEDIA + "/pc-163-diff2-nerfed.png"
const OUT_LATE := MEDIA + "/pc-163-diff4-late-pressure.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc163 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc163 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc163 capture: no MatchController")
		quit(1)
		return
	var st = controller.state
	if st.phase != MatchState.Phase.BATTLE:
		push_error("pc163 capture: expected BATTLE on enter, got %s" % st.phase)
		quit(1)
		return
	## 契约：难 0 基线；难 2 中间档（单次 1）；难 4 后期档（单次 1、间隔更短、编制更大）。
	if AutoCombat.is_late_spawn_pressure(st.difficulty) or AutoCombat.is_mid_spawn_pressure(st.difficulty):
		push_error("pc163 capture: standalone match should start at difficulty 0")
		quit(1)
		return
	var early_iv := float(AutoCombat.enemy_spawn_interval(0))
	var mid_iv := float(AutoCombat.enemy_spawn_interval(2))
	var late_iv := float(AutoCombat.enemy_spawn_interval(4))
	if not (late_iv < mid_iv and mid_iv < early_iv):
		push_error("pc163 capture: interval gradient broken")
		quit(1)
		return
	if int(AutoCombat.enemy_spawn_batch(2)) != 1 or int(AutoCombat.enemy_spawn_batch(3)) != 1:
		push_error("pc163 capture: mid batch must stay 1")
		quit(1)
		return
	if int(AutoCombat.enemy_spawn_batch(4)) != 1:
		push_error("pc163 capture: late batch must be 1")
		quit(1)
		return
	if int(AutoCombat.wave_army_count(2)) <= int(AutoCombat.wave_army_count(0)):
		push_error("pc163 capture: diff2 wave must exceed early")
		quit(1)
		return
	if int(AutoCombat.wave_army_count(2)) >= int(AutoCombat.wave_army_count(4)):
		push_error("pc163 capture: diff2 wave must stay below late")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.FARM)
	if not controller.try_place_at(Vector2i(0, 1)):
		push_error("pc163 capture: place farm failed")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.BARRACKS)
	if not controller.try_place_at(Vector2i(1, 1)):
		push_error("pc163 capture: place barracks failed")
		quit(1)
		return
	## 难 0：3 拍 × 单次 1 → 3 兵。
	for _i in 3:
		AutoCombat.tick_enemy_spawns(st, early_iv)
	var early_live := int(st.count_living_raiders())
	if early_live != 3:
		push_error("pc163 capture: early want 3 enemies got %d" % early_live)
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
	img_early.save_png(ARTIFACTS + "/pc-163-diff0-baseline.png")
	## 难 2 中间档：3 拍 × 单次 1 → 3 兵（编制更大但节奏不翻倍）。
	_reset_enemies(st, 2)
	for _j in 3:
		AutoCombat.tick_enemy_spawns(st, mid_iv)
	var mid_live := int(st.count_living_raiders())
	if mid_live != 3:
		push_error("pc163 capture: mid want 3 enemies got %d" % mid_live)
		quit(1)
		return
	st.last_income_note = "难2削弱·间隔%.2fs·单次1·场上%d/编制%d" % [
		mid_iv,
		mid_live,
		int(st.enemy_spawn_total),
	]
	controller.state_changed.emit()
	await process_frame
	await process_frame
	var img_mid: Image = match_screen.get_viewport().get_texture().get_image()
	img_mid.save_png(OUT_MID)
	img_mid.save_png(ARTIFACTS + "/pc-163-diff2-nerfed.png")
	## 难 4 后期档：3 拍 × 单次 1 → 3 兵（编制更大、间隔更短）。
	_reset_enemies(st, 4)
	for _k in 3:
		AutoCombat.tick_enemy_spawns(st, late_iv)
	var late_live := int(st.count_living_raiders())
	if late_live != 3:
		push_error("pc163 capture: late want 3 enemies got %d" % late_live)
		quit(1)
		return
	if int(st.enemy_spawn_total) <= int(AutoCombat.wave_army_count(2)):
		push_error("pc163 capture: late total must exceed mid wave")
		quit(1)
		return
	st.last_income_note = "难4后期·间隔%.2fs·单次1·场上%d/编制%d" % [
		late_iv,
		late_live,
		int(st.enemy_spawn_total),
	]
	controller.state_changed.emit()
	await process_frame
	await process_frame
	var img_late: Image = match_screen.get_viewport().get_texture().get_image()
	img_late.save_png(OUT_LATE)
	img_late.save_png(ARTIFACTS + "/pc-163-diff4-late-pressure.png")
	print(
		"PC163_OK early_iv=%.3f mid_iv=%.3f late_iv=%.3f early=%d mid=%d late=%d wave0=%d wave2=%d wave4=%d outs=%s|%s|%s"
		% [
			early_iv,
			mid_iv,
			late_iv,
			early_live,
			mid_live,
			late_live,
			int(AutoCombat.wave_army_count(0)),
			int(AutoCombat.wave_army_count(2)),
			int(AutoCombat.wave_army_count(4)),
			OUT_EARLY,
			OUT_MID,
			OUT_LATE,
		]
	)
	quit(0)


func _reset_enemies(st, difficulty: int) -> void:
	st.difficulty = difficulty
	AutoCombat.prepare_enemy_spawn_queue(st)
	for ent in st.entities:
		if ent != null and ent.alive and ent.faction == MatchState.Faction.ENEMY and not ent.def.is_building:
			ent.alive = false
	st.remove_dead_from_occupancy()
