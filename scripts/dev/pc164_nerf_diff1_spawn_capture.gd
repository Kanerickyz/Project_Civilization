extends SceneTree
## GUI 截图：PC-164 削弱难 1 编制；难 0 更轻；难 2 中间档仍高于难 1。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/agent/repos/Project_Civilization/.artifacts"
const OUT_DIFF0 := MEDIA + "/pc-164-diff0-lighter.png"
const OUT_DIFF1 := MEDIA + "/pc-164-diff1-nerfed.png"
const OUT_DIFF2 := MEDIA + "/pc-164-diff2-above-diff1.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc164 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc164 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc164 capture: no MatchController")
		quit(1)
		return
	var st = controller.state
	if st.phase != MatchState.Phase.BATTLE:
		push_error("pc164 capture: expected BATTLE on enter, got %s" % st.phase)
		quit(1)
		return
	if AutoCombat.is_late_spawn_pressure(st.difficulty) or AutoCombat.is_mid_spawn_pressure(st.difficulty):
		push_error("pc164 capture: standalone match should start at difficulty 0")
		quit(1)
		return

	var wave0 := int(AutoCombat.wave_army_count(0))
	var wave1 := int(AutoCombat.wave_army_count(1))
	var wave2 := int(AutoCombat.wave_army_count(2))
	var out0 := int(AutoCombat.outpost_raider_count(0))
	var out1 := int(AutoCombat.outpost_raider_count(1))
	if wave0 != 8 or out0 != 4:
		push_error("pc164 capture: diff0 expect wave=8 outpost=4 got %d/%d" % [wave0, out0])
		quit(1)
		return
	if wave1 != 10 or out1 != 5:
		push_error("pc164 capture: diff1 expect wave=10 outpost=5 got %d/%d" % [wave1, out1])
		quit(1)
		return
	if not (wave0 < wave1 and wave1 < wave2):
		push_error("pc164 capture: wave gradient broken %d<%d<%d" % [wave0, wave1, wave2])
		quit(1)
		return
	if not (out0 < out1 and out1 < int(AutoCombat.outpost_raider_count(2))):
		push_error("pc164 capture: outpost gradient broken")
		quit(1)
		return

	var early_iv := float(AutoCombat.enemy_spawn_interval(0))
	var d1_iv := float(AutoCombat.enemy_spawn_interval(1))
	var mid_iv := float(AutoCombat.enemy_spawn_interval(2))
	if not is_equal_approx(early_iv, d1_iv):
		push_error("pc164 capture: diff0/1 should share baseline interval")
		quit(1)
		return

	controller.select_build(EntityDef.Kind.FARM)
	if not controller.try_place_at(Vector2i(0, 1)):
		push_error("pc164 capture: place farm failed")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.BARRACKS)
	if not controller.try_place_at(Vector2i(1, 1)):
		push_error("pc164 capture: place barracks failed")
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(ARTIFACTS)
	DirAccess.make_dir_recursive_absolute(MEDIA)

	## 难 0：更轻编制，3 拍 × 单次 1 → 3 兵。
	for _i in 3:
		AutoCombat.tick_enemy_spawns(st, early_iv)
	var live0 := int(st.count_living_raiders())
	if live0 != 3:
		push_error("pc164 capture: diff0 want 3 enemies got %d" % live0)
		quit(1)
		return
	st.last_income_note = "难0更轻·据点编%d×2=%d·场上%d" % [out0, int(st.enemy_spawn_total), live0]
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.2).timeout
	var img0: Image = match_screen.get_viewport().get_texture().get_image()
	img0.save_png(OUT_DIFF0)
	img0.save_png(ARTIFACTS + "/pc-164-diff0-lighter.png")

	## 难 1：收编制后仍高于难 0（据点战总编制 5×2=10，原 7×2=14）。
	_reset_enemies(st, 1)
	for _j in 3:
		AutoCombat.tick_enemy_spawns(st, d1_iv)
	var live1 := int(st.count_living_raiders())
	if live1 != 3:
		push_error("pc164 capture: diff1 want 3 enemies got %d" % live1)
		quit(1)
		return
	st.last_income_note = "难1削弱·据点编%d×2=%d·场上%d" % [
		out1,
		int(st.enemy_spawn_total),
		live1,
	]
	controller.state_changed.emit()
	await process_frame
	await process_frame
	var img1: Image = match_screen.get_viewport().get_texture().get_image()
	img1.save_png(OUT_DIFF1)
	img1.save_png(ARTIFACTS + "/pc-164-diff1-nerfed.png")

	## 难 2：中间档仍明显高于难 1。
	_reset_enemies(st, 2)
	for _k in 3:
		AutoCombat.tick_enemy_spawns(st, mid_iv)
	var live2 := int(st.count_living_raiders())
	if live2 != 3:
		push_error("pc164 capture: diff2 want 3 enemies got %d" % live2)
		quit(1)
		return
	st.last_income_note = "难2中间档·据点编%d×2=%d·场上%d" % [
		int(AutoCombat.outpost_raider_count(2)),
		int(st.enemy_spawn_total),
		live2,
	]
	controller.state_changed.emit()
	await process_frame
	await process_frame
	var img2: Image = match_screen.get_viewport().get_texture().get_image()
	img2.save_png(OUT_DIFF2)
	img2.save_png(ARTIFACTS + "/pc-164-diff2-above-diff1.png")

	print(
		"PC164_DIFF1_NERF_OK wave=%d→%d→%d outpost=%d→%d live=%d/%d/%d %s %s %s"
		% [wave0, wave1, wave2, out0, out1, live0, live1, live2, OUT_DIFF0, OUT_DIFF1, OUT_DIFF2]
	)
	quit(0)


func _reset_enemies(st, difficulty: int) -> void:
	st.difficulty = difficulty
	AutoCombat.prepare_enemy_spawn_queue(st)
	for ent in st.entities:
		if ent != null and ent.alive and ent.faction == MatchState.Faction.ENEMY and not ent.def.is_building:
			ent.alive = false
	st.remove_dead_from_occupancy()
