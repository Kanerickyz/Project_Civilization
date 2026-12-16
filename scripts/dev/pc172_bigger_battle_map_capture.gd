extends SceneTree
## GUI 截图：PC-172 战场扩为 7×12（v0.1.125）。
## 勿标注 MatchController 等依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/opt/cursor/artifacts"
const OUT := MEDIA + "/pc-172-bigger-battle-map.png"
const ART_OUT := ARTIFACTS + "/pc-172-bigger-battle-map.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var session = root.get_node_or_null("RunSession")
	if session == null:
		push_error("pc172 capture: RunSession missing")
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(MEDIA)
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)

	if MatchState.COLS != 7 or MatchState.ROWS != 12 or MatchState.PLAYER_MAX_ROW != 5:
		push_error(
			"pc172 capture: expected 7×12 half<=5, got %d×%d max_row=%d"
			% [MatchState.COLS, MatchState.ROWS, MatchState.PLAYER_MAX_ROW]
		)
		quit(1)
		return

	session.begin_run(172)
	if not session.enter_first_battle():
		push_error("pc172 capture: enter_first_battle failed")
		quit(1)
		return
	var cfg: Dictionary = session.take_pending_battle_config()
	session.pending_node_id = int(cfg.get("node_id", -1))
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc172 capture: match open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(1.0).timeout

	var match_screen := root.get_tree().current_scene
	if match_screen == null:
		push_error("pc172 capture: current_scene missing")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		controller = match_screen.find_child("MatchController", true, false)
	if controller == null:
		push_error("pc172 capture: MatchController missing")
		quit(1)
		return
	var st = controller.state
	if st == null:
		push_error("pc172 capture: state missing")
		quit(1)
		return
	## 暂停战斗节拍，固定盘面展示扩图后的格线与半场分界。
	controller._running_battle = false
	st.phase = MatchState.Phase.ECONOMY
	var hall = st.entity_at(MatchState.town_hall_cell())
	if hall == null or hall.def == null or hall.def.kind != EntityDef.Kind.TOWN_HALL:
		push_error("pc172 capture: town hall not at center bottom")
		quit(1)
		return
	var top := MatchState.ROWS - 1
	var outposts := 0
	for entity in st.entities:
		if entity == null or not entity.alive or entity.def == null:
			continue
		if entity.def.kind == EntityDef.Kind.OUTPOST and entity.cell.y == top:
			outposts += 1
	if outposts < 1:
		push_error("pc172 capture: expected outpost on top row %d" % top)
		quit(1)
		return

	controller.state_changed.emit()
	await process_frame
	await create_timer(0.25).timeout

	if not _save_shot(OUT):
		quit(1)
		return
	_copy_file(OUT, ART_OUT)
	print(
		"PC172_BIGGER_MAP_OK path=%s cols=%d rows=%d half=%d outposts=%d"
		% [OUT, MatchState.COLS, MatchState.ROWS, MatchState.PLAYER_MAX_ROW, outposts]
	)
	quit(0)


func _save_shot(path: String) -> bool:
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null or img.get_width() < 8:
		push_error("pc172 capture: empty screenshot %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := img.save_png(path)
	if err != OK:
		push_error("pc172 capture: save_png failed %s" % path)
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
