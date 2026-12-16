extends SceneTree
## GUI 截图：即时战进关即开战 + 敌军逐步刷（开局不满场）。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const OUT_EARLY := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-realtime-combat-early.png"
const OUT_MID := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-realtime-combat-mid.png"
const OUT_EARLY_COPY := "/agent/repos/Project_Civilization/.artifacts/pc-realtime-combat-early.png"
const OUT_MID_COPY := "/agent/repos/Project_Civilization/.artifacts/pc-realtime-combat-mid.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc_realtime capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc_realtime capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc_realtime capture: no MatchController")
		quit(1)
		return
	var st = controller.state
	if st.phase != MatchState.Phase.BATTLE:
		push_error("pc_realtime capture: expected BATTLE on enter, got %s" % st.phase)
		quit(1)
		return
	var btn_battle = match_screen.get_node_or_null("%StartBattle")
	if btn_battle != null and btn_battle.visible:
		push_error("pc_realtime capture: StartBattle should be hidden")
		quit(1)
		return
	var btn_deploy = match_screen.get_node_or_null("%ToDeploy")
	if btn_deploy != null and btn_deploy.visible:
		push_error("pc_realtime capture: ToDeploy should be hidden")
		quit(1)
		return
	## 开局：队列已备、场上敌军机动单位为 0。
	var living0 := int(st.count_living_raiders())
	var queued0 := int(st.enemy_spawn_remaining())
	if living0 != 0:
		push_error("pc_realtime capture: early field should be empty, got %d" % living0)
		quit(1)
		return
	if queued0 <= 0:
		push_error("pc_realtime capture: expected queued enemies on enter")
		quit(1)
		return
	## 放一座兵营+农田，证明即时战可建造。
	controller.select_build(EntityDef.Kind.FARM)
	if not controller.try_place_at(Vector2i(0, 1)):
		push_error("pc_realtime capture: place farm failed")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.BARRACKS)
	if not controller.try_place_at(Vector2i(1, 1)):
		push_error("pc_realtime capture: place barracks failed")
		quit(1)
		return
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.25).timeout
	DirAccess.make_dir_recursive_absolute("/agent/repos/Project_Civilization/.artifacts")
	var img_early: Image = match_screen.get_viewport().get_texture().get_image()
	img_early.save_png(OUT_EARLY)
	img_early.save_png(OUT_EARLY_COPY)
	## 快进宽限 + 若干刷兵间隔（约 3 兵），仍远少于满编。
	var total := int(st.enemy_spawn_total)
	AutoCombat.tick_enemy_spawns(st, AutoCombat.ENEMY_SPAWN_GRACE)
	for _i in 3:
		AutoCombat.tick_enemy_spawns(st, AutoCombat.ENEMY_SPAWN_INTERVAL)
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.35).timeout
	var living_mid := int(st.count_living_raiders())
	if living_mid <= 0:
		push_error("pc_realtime capture: mid should have some enemies")
		quit(1)
		return
	if living_mid >= total:
		push_error("pc_realtime capture: mid should not dump full army (%d/%d)" % [living_mid, total])
		quit(1)
		return
	if st.enemy_army_spawned():
		push_error("pc_realtime capture: mid must not mark army complete")
		quit(1)
		return
	var img_mid: Image = match_screen.get_viewport().get_texture().get_image()
	img_mid.save_png(OUT_MID)
	img_mid.save_png(OUT_MID_COPY)
	print(
		"PC_REALTIME_OK early_q=%d mid_live=%d/%d early=%s mid=%s"
		% [queued0, living_mid, total, OUT_EARLY, OUT_MID]
	)
	quit(0)
