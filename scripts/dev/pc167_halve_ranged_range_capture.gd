extends SceneTree
## GUI 截图：PC-167 远程单位射程砍半（玩家弓/弩与敌军投石/一窝蜂统一）。
## 勿标注 MatchController 等依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/opt/cursor/artifacts"
const OUT_MAIN := MEDIA + "/pc-167-halved-ranged-range.png"
const OUT_COPY := ARTIFACTS + "/pc-167-halved-ranged-range.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc167 capture: match open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var controller = _find_match_controller()
	if controller == null:
		push_error("pc167 capture: MatchController missing")
		quit(1)
		return

	var st = controller.state
	## 暂停战斗节拍，固定盘面展示射程对照。
	controller._running_battle = false
	st.food = 240
	st.gold = 160
	st.wood = 200
	st.age = MatchState.Age.FEUDAL
	st.difficulty = 4
	st.battle_goal = MatchState.BattleGoal.CLEAR_WAVES
	st.phase = MatchState.Phase.ECONOMY
	st.reset_board()
	st.idle_villagers = 1
	st.population = 1
	st.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	st.spawn(ContentCatalog.archery_range(), MatchState.Faction.PLAYER, Vector2i(0, 1))
	## 玩家远程：弓与弩站在下半场前排。
	var archer = st.spawn(ContentCatalog.archer(), MatchState.Faction.PLAYER, Vector2i(1, 3))
	var xbow = st.spawn(ContentCatalog.crossbowman(), MatchState.Faction.PLAYER, Vector2i(3, 3))
	## 敌军远程/溅射：站在中上，距玩家约 2～3 格（砍半后需更近才能出手）。
	var enemy_archer = st.spawn_at_pos(
		ContentCatalog.archer(), MatchState.Faction.ENEMY, Vector2(1.0, 5.5)
	)
	var mangonel = st.spawn_at_pos(
		ContentCatalog.mangonel(), MatchState.Faction.ENEMY, Vector2(2.5, 6.0)
	)
	var nest = st.spawn_at_pos(
		ContentCatalog.nest_of_bees(), MatchState.Faction.ENEMY, Vector2(4.0, 5.8)
	)
	if archer == null or xbow == null or enemy_archer == null or mangonel == null or nest == null:
		push_error("pc167 capture: spawn failed")
		quit(1)
		return
	st.sync_population_from_living()
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.3).timeout

	var ar := float(ContentCatalog.archer().attack_range)
	var xb := float(ContentCatalog.crossbowman().attack_range)
	var mg := float(ContentCatalog.mangonel().attack_range)
	var nb := float(ContentCatalog.nest_of_bees().attack_range)
	if ar > 2.0 or xb > 2.0 or mg > 2.0 or nb > 2.0:
		push_error(
			"pc167 capture: expected halved ranges, got ar=%.2f xb=%.2f mg=%.2f nb=%.2f"
			% [ar, xb, mg, nb]
		)
		quit(1)
		return
	if ar < 1.6 or xb < 1.6 or mg < 1.6 or nb < 1.6:
		push_error(
			"pc167 capture: halved ranges too short, got ar=%.2f xb=%.2f mg=%.2f nb=%.2f"
			% [ar, xb, mg, nb]
		)
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(MEDIA)
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)
	if not _save_shot(OUT_MAIN):
		quit(1)
		return
	_copy_file(OUT_MAIN, OUT_COPY)
	print(
		"PC167_HALVE_RANGED_OK ar=%.2f xb=%.2f mg=%.2f nb=%.2f version=%s %s"
		% [
			ar,
			xb,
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
		push_error("pc167 capture: no image for %s" % path)
		return false
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc167 capture: save failed %s for %s" % [save_err, path])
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
