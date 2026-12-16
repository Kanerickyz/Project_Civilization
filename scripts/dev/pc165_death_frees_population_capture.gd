extends SceneTree
## GUI 截图：单位死亡后人口占用下降（HUD 人口 x/y）。
## 勿标注 MatchController 等依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/opt/cursor/artifacts"
const OUT_BEFORE := MEDIA + "/pc-165-pop-before-death.png"
const OUT_AFTER := MEDIA + "/pc-165-death-frees-population.png"
const OUT_BEFORE_COPY := ARTIFACTS + "/pc-165-pop-before-death.png"
const OUT_AFTER_COPY := ARTIFACTS + "/pc-165-death-frees-population.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc165 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var controller = _find_match_controller()
	if controller == null:
		push_error("pc165 capture: MatchController missing")
		quit(1)
		return

	var st = controller.state
	## 暂停战斗节拍，避免截图过程中刷敌/结算打断样本。
	controller._running_battle = false
	st.food = 200
	st.gold = 200
	st.wood = 200
	st.age = MatchState.Age.DARK
	st.phase = MatchState.Phase.ECONOMY
	## 清空盘面后摆可控样本：磨坊(占1) + 两矛兵(各占1) + 闲置村民1。
	st.reset_board()
	st.idle_villagers = 1
	st.population = 1
	st.phase = MatchState.Phase.ECONOMY
	st.spawn(ContentCatalog.town_hall(), MatchState.Faction.PLAYER, Vector2i(2, 0))
	var mill = st.spawn(ContentCatalog.mill(), MatchState.Faction.PLAYER, Vector2i(0, 1))
	var spear_a = st.spawn(ContentCatalog.spearman(), MatchState.Faction.PLAYER, Vector2i(1, 1))
	var spear_b = st.spawn(ContentCatalog.spearman(), MatchState.Faction.PLAYER, Vector2i(2, 1))
	if mill == null or spear_a == null or spear_b == null:
		push_error("pc165 capture: setup spawn failed")
		quit(1)
		return
	st.sync_population_from_living()
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.25).timeout

	var pop_before: int = int(st.population)
	var cap: int = int(st.population_cap())
	## 村民1 + 磨坊1 + 矛兵2 = 4
	if pop_before != 4:
		push_error("pc165 capture: before pop want 4 got %d" % pop_before)
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(MEDIA)
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)
	if not _save_shot(OUT_BEFORE):
		quit(1)
		return
	_copy_file(OUT_BEFORE, OUT_BEFORE_COPY)

	spear_a.take_damage(spear_a.hp)
	spear_b.take_damage(spear_b.hp)
	st.remove_dead_from_occupancy()
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.25).timeout

	var pop_after: int = int(st.population)
	## 两矛兵死亡释放 2：剩村民1 + 磨坊1 = 2
	if pop_after != 2:
		push_error("pc165 capture: after death pop want 2 got %d (before=%d)" % [pop_after, pop_before])
		quit(1)
		return
	if not _save_shot(OUT_AFTER):
		quit(1)
		return
	_copy_file(OUT_AFTER, OUT_AFTER_COPY)
	print(
		"PC165_DEATH_FREES_POP_OK before=%d/%d after=%d/%d version=%s %s"
		% [
			pop_before,
			cap,
			pop_after,
			st.population_cap(),
			ProjectSettings.get_setting("application/config/version"),
			OUT_AFTER,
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
		push_error("pc165 capture: no image for %s" % path)
		return false
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc165 capture: save failed %s for %s" % [save_err, path])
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
