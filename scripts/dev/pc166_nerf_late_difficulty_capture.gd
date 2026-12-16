extends SceneTree
## GUI 截图：PC-166 削弱难 4+（间隔≈0.63s、单次 1、编制已收）；难 2 仍更轻；难 0 基线。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/agent/repos/Project_Civilization/.artifacts"
const OUT_MID := MEDIA + "/pc-166-diff2-mid.png"
const OUT_LATE := MEDIA + "/pc-166-diff4-nerfed.png"
const OUT_HARD := MEDIA + "/pc-166-diff8-finale.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc166 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc166 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc166 capture: no MatchController")
		quit(1)
		return
	var st = controller.state
	if st.phase != MatchState.Phase.BATTLE:
		push_error("pc166 capture: expected BATTLE on enter, got %s" % st.phase)
		quit(1)
		return
	if AutoCombat.is_late_spawn_pressure(st.difficulty) or AutoCombat.is_mid_spawn_pressure(st.difficulty):
		push_error("pc166 capture: standalone match should start at difficulty 0")
		quit(1)
		return
	var mid_iv := float(AutoCombat.enemy_spawn_interval(2))
	var late_iv := float(AutoCombat.enemy_spawn_interval(4))
	if not (late_iv < mid_iv):
		push_error("pc166 capture: late interval must stay shorter than mid")
		quit(1)
		return
	if int(AutoCombat.enemy_spawn_batch(2)) != 1 or int(AutoCombat.enemy_spawn_batch(4)) != 1:
		push_error("pc166 capture: mid/late batch must be 1")
		quit(1)
		return
	if int(AutoCombat.wave_army_count(4)) <= int(AutoCombat.wave_army_count(2)):
		push_error("pc166 capture: diff4 wave must exceed mid")
		quit(1)
		return
	if int(AutoCombat.wave_army_count(8)) <= int(AutoCombat.wave_army_count(4)):
		push_error("pc166 capture: diff8 wave must exceed diff4")
		quit(1)
		return
	var kinds4 := {}
	for raw in AutoCombat.build_enemy_kind_list(4, int(AutoCombat.wave_army_count(4))):
		kinds4[int(raw)] = true
	if kinds4.has(int(EntityDef.Kind.MANGONEL)):
		push_error("pc166 capture: diff4 must delay mangonel")
		quit(1)
		return
	if not kinds4.has(int(EntityDef.Kind.CROSSBOWMAN)) or not kinds4.has(int(EntityDef.Kind.MAN_AT_ARMS)):
		push_error("pc166 capture: diff4 should include xbow/maa")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.FARM)
	if not controller.try_place_at(Vector2i(0, 1)):
		push_error("pc166 capture: place farm failed")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.BARRACKS)
	if not controller.try_place_at(Vector2i(1, 1)):
		push_error("pc166 capture: place barracks failed")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)
	DirAccess.make_dir_recursive_absolute(MEDIA)
	## 难 2：3 拍 × 单次 1 → 3 兵。
	_reset_enemies(st, 2)
	for _i in 3:
		AutoCombat.tick_enemy_spawns(st, mid_iv)
	var mid_live := int(st.count_living_raiders())
	if mid_live != 3:
		push_error("pc166 capture: mid want 3 enemies got %d" % mid_live)
		quit(1)
		return
	st.last_income_note = "难2·间隔%.2fs·单次1·场上%d/编制%d" % [
		mid_iv,
		mid_live,
		int(st.enemy_spawn_total),
	]
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.2).timeout
	var img_mid: Image = match_screen.get_viewport().get_texture().get_image()
	img_mid.save_png(OUT_MID)
	img_mid.save_png(ARTIFACTS + "/pc-166-diff2-mid.png")
	## 难 4 削弱后：3 拍 × 单次 1 → 3 兵（编制更大、间隔更短）。
	_reset_enemies(st, 4)
	for _j in 3:
		AutoCombat.tick_enemy_spawns(st, late_iv)
	var late_live := int(st.count_living_raiders())
	if late_live != 3:
		push_error("pc166 capture: late want 3 enemies got %d" % late_live)
		quit(1)
		return
	if int(st.enemy_spawn_total) <= int(AutoCombat.wave_army_count(2)):
		push_error("pc166 capture: late total must exceed mid wave")
		quit(1)
		return
	st.last_income_note = "难4削弱·间隔%.2fs·单次1·场上%d/编制%d" % [
		late_iv,
		late_live,
		int(st.enemy_spawn_total),
	]
	controller.state_changed.emit()
	await process_frame
	await process_frame
	var img_late: Image = match_screen.get_viewport().get_texture().get_image()
	img_late.save_png(OUT_LATE)
	img_late.save_png(ARTIFACTS + "/pc-166-diff4-nerfed.png")
	## 难 8 终局：编制更大、混编更复杂；节奏仍单次 1。
	_reset_enemies(st, 8)
	for _k in 3:
		AutoCombat.tick_enemy_spawns(st, late_iv)
	var hard_live := int(st.count_living_raiders())
	if hard_live != 3:
		push_error("pc166 capture: hard want 3 enemies got %d" % hard_live)
		quit(1)
		return
	st.last_income_note = "难8终局·间隔%.2fs·单次1·场上%d/编制%d" % [
		late_iv,
		hard_live,
		int(st.enemy_spawn_total),
	]
	controller.state_changed.emit()
	await process_frame
	await process_frame
	var img_hard: Image = match_screen.get_viewport().get_texture().get_image()
	img_hard.save_png(OUT_HARD)
	img_hard.save_png(ARTIFACTS + "/pc-166-diff8-finale.png")
	print(
		"PC166_OK mid_iv=%.3f late_iv=%.3f mid=%d late=%d hard=%d wave2=%d wave4=%d wave8=%d outs=%s|%s|%s"
		% [
			mid_iv,
			late_iv,
			mid_live,
			late_live,
			hard_live,
			int(AutoCombat.wave_army_count(2)),
			int(AutoCombat.wave_army_count(4)),
			int(AutoCombat.wave_army_count(8)),
			OUT_MID,
			OUT_LATE,
			OUT_HARD,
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
