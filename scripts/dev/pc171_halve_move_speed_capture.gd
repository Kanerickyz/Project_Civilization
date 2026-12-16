extends SceneTree
## GUI 截图：PC-171 全员可移动单位移速砍半（玩家与敌军共用 ContentCatalog）。
## 勿标注 MatchController 等依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/opt/cursor/artifacts"
const OUT_MAIN := MEDIA + "/pc-171-halved-move-speed.png"
const OUT_COPY := ARTIFACTS + "/pc-171-halved-move-speed.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc171 capture: match open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var controller = _find_match_controller()
	if controller == null:
		push_error("pc171 capture: MatchController missing")
		quit(1)
		return

	var st = controller.state
	## 暂停战斗节拍，固定盘面展示多兵种移速对照。
	controller._running_battle = false
	st.food = 240
	st.gold = 160
	st.wood = 200
	st.age = MatchState.Age.FEUDAL
	st.difficulty = 2
	st.battle_goal = MatchState.BattleGoal.CLEAR_WAVES
	st.phase = MatchState.Phase.ECONOMY
	st.reset_board()
	st.idle_villagers = 1
	st.population = 1
	st.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	st.spawn(ContentCatalog.barracks(), MatchState.Faction.PLAYER, Vector2i(0, 1))
	st.spawn(ContentCatalog.stable(), MatchState.Faction.PLAYER, Vector2i(4, 1))
	## 玩家：慢步兵 / 骑兵 / 冲车，拉开相对移速可读性。
	var spear = st.spawn(ContentCatalog.spearman(), MatchState.Faction.PLAYER, Vector2i(1, 3))
	var horse = st.spawn(ContentCatalog.horseman(), MatchState.Faction.PLAYER, Vector2i(2, 3))
	var ram = st.spawn(ContentCatalog.battering_ram(), MatchState.Faction.PLAYER, Vector2i(3, 2))
	## 敌军：掠夺者 + 溅射攻城，共用同一套砍半移速。
	var raider = st.spawn_at_pos(
		ContentCatalog.raider(), MatchState.Faction.ENEMY, Vector2(1.5, 6.0)
	)
	var mangonel = st.spawn_at_pos(
		ContentCatalog.mangonel(), MatchState.Faction.ENEMY, Vector2(3.5, 6.2)
	)
	if spear == null or horse == null or ram == null or raider == null or mangonel == null:
		push_error("pc171 capture: spawn failed")
		quit(1)
		return
	st.sync_population_from_living()
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.3).timeout

	var sp := float(ContentCatalog.spearman().move_speed)
	var hs := float(ContentCatalog.horseman().move_speed)
	var rm := float(ContentCatalog.battering_ram().move_speed)
	var rd := float(ContentCatalog.raider().move_speed)
	var mg := float(ContentCatalog.mangonel().move_speed)
	var nb := float(ContentCatalog.nest_of_bees().move_speed)
	if sp > 1.0 or hs > 1.5 or rm > 0.6 or rd > 1.3 or mg > 0.5 or nb > 0.55:
		push_error(
			"pc171 capture: expected halved speeds, got sp=%.3f hs=%.3f rm=%.3f rd=%.3f mg=%.3f nb=%.3f"
			% [sp, hs, rm, rd, mg, nb]
		)
		quit(1)
		return
	if sp < 0.9 or hs < 1.35 or rm < 0.5 or rd < 1.15 or mg < 0.45 or nb < 0.5:
		push_error(
			"pc171 capture: halved speeds too low, got sp=%.3f hs=%.3f rm=%.3f rd=%.3f mg=%.3f nb=%.3f"
			% [sp, hs, rm, rd, mg, nb]
		)
		quit(1)
		return
	if hs <= sp or rm >= sp:
		push_error("pc171 capture: relative speed order broken")
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(MEDIA)
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)
	if not _save_shot(OUT_MAIN):
		quit(1)
		return
	_copy_file(OUT_MAIN, OUT_COPY)
	print(
		"PC171_HALVE_MOVE_OK sp=%.3f hs=%.3f rm=%.3f rd=%.3f mg=%.3f nb=%.3f version=%s %s"
		% [
			sp,
			hs,
			rm,
			rd,
			mg,
			nb,
			ProjectSettings.get_setting("application/config/version"),
			OUT_MAIN,
		]
	)
	quit(0)


func _find_match_controller():
	var scene := current_scene
	if scene == null:
		return null
	var direct = scene.get_node_or_null("MatchController")
	if direct != null:
		return direct
	return scene.find_child("MatchController", true, false)


func _save_shot(path: String) -> bool:
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc171 capture: no image for %s" % path)
		return false
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc171 capture: save failed %s for %s" % [save_err, path])
		return false
	return true


func _copy_file(src: String, dst: String) -> void:
	var bytes := FileAccess.get_file_as_bytes(src)
	if bytes.is_empty():
		return
	var f := FileAccess.open(dst, FileAccess.WRITE)
	if f == null:
		return
	f.store_buffer(bytes)
	f.close()
