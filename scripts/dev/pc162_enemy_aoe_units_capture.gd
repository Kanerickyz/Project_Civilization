extends SceneTree
## GUI 截图：PC-162 敌军溅射单位（投石机 / 一窝蜂）接入中后期混编。
## 勿标注 MatchController 等依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/opt/cursor/artifacts"
const MAIN_OUT := MEDIA + "/pc-162-enemy-aoe-units.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc162 capture: match open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc162 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc162 capture: MatchController missing")
		quit(1)
		return
	var st = controller.state
	st.difficulty = 8
	st.battle_goal = MatchState.BattleGoal.CLEAR_WAVES
	st.food = 240
	st.gold = 160
	st.wood = 200
	st.age = MatchState.Age.FEUDAL
	## 清空既有敌军机动单位，按终局难度重建编制并立刻上场。
	for ent in st.entities:
		if ent != null and ent.alive and ent.faction == MatchState.Faction.ENEMY and not ent.def.is_building:
			ent.alive = false
	st.remove_dead_from_occupancy()
	AutoCombat.prepare_enemy_spawn_queue(st)
	AutoCombat.flush_enemy_spawn_queue(st)
	controller.select_build(EntityDef.Kind.BARRACKS)
	controller.try_place_at(Vector2i(0, 2))
	controller.select_build(EntityDef.Kind.ARCHERY_RANGE)
	controller.try_place_at(Vector2i(4, 2))
	## 密集矛兵簇，便于看见溅射伤。
	for cell in [Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(2, 4)]:
		st.spawn(ContentCatalog.spearman(), MatchState.Faction.PLAYER, cell)
	var kind_counts: Dictionary = {}
	var enemy_n := 0
	var splash_n := 0
	for ent in st.entities:
		if ent == null or not ent.alive:
			continue
		if ent.faction != MatchState.Faction.ENEMY or ent.def == null or ent.def.is_building:
			continue
		enemy_n += 1
		var k := int(ent.def.kind)
		kind_counts[k] = int(kind_counts.get(k, 0)) + 1
		if float(ent.def.splash_radius) > 0.0:
			splash_n += 1
	if not kind_counts.has(int(EntityDef.Kind.MANGONEL)):
		push_error("pc162 capture: missing mangonel in %s" % str(kind_counts))
		quit(1)
		return
	if not kind_counts.has(int(EntityDef.Kind.NEST_OF_BEES)):
		push_error("pc162 capture: missing nest_of_bees in %s" % str(kind_counts))
		quit(1)
		return
	if splash_n < 2:
		push_error("pc162 capture: expected splash units on field, got %d" % splash_n)
		quit(1)
		return
	## 推进几帧战斗，溅射命中产生闪白/投掷物。
	var raider_def = ContentCatalog.raider()
	for _i in 20:
		AutoCombat.process_battle(st, 0.12, raider_def)
	controller.state_changed.emit()
	st.last_income_note = "PC-162·溅射 投石%d 蜂%d·敌%d" % [
		int(kind_counts.get(int(EntityDef.Kind.MANGONEL), 0)),
		int(kind_counts.get(int(EntityDef.Kind.NEST_OF_BEES), 0)),
		enemy_n,
	]
	controller.state_changed.emit()
	await process_frame
	await process_frame
	DirAccess.make_dir_recursive_absolute(MEDIA)
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)
	if not _save_shot(MAIN_OUT):
		quit(1)
		return
	_copy_file(MAIN_OUT, ARTIFACTS + "/pc-162-enemy-aoe-units.png")
	print(
		"PC162_ENEMY_AOE_OK %s enemies=%d splash=%d kinds=%s"
		% [MAIN_OUT, enemy_n, splash_n, str(kind_counts)]
	)
	quit(0)


func _save_shot(path: String) -> bool:
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc162 capture: null image")
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc162 capture: save failed %s" % save_err)
		return false
	return true


func _copy_file(src: String, dst: String) -> bool:
	var bytes := FileAccess.get_file_as_bytes(src)
	if bytes.is_empty():
		return false
	var f := FileAccess.open(dst, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	f.close()
	return true
