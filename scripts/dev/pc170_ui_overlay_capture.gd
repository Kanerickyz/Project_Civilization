extends SceneTree
## GUI 截图：对局 HUD CanvasLayer 覆盖于战场之上（v0.1.123）。
## 勿标注依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/opt/cursor/artifacts"
const OUT := MEDIA + "/pc-170-ui-overlay-hud.png"
const ART_OUT := ARTIFACTS + "/pc-170-ui-overlay-hud.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var session = root.get_node_or_null("RunSession")
	if session == null:
		push_error("pc170 capture: RunSession missing")
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(MEDIA)
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)

	session.begin_run(170)
	if not session.enter_first_battle():
		push_error("pc170 capture: enter_first_battle failed")
		quit(1)
		return
	var cfg: Dictionary = session.take_pending_battle_config()
	session.pending_node_id = int(cfg.get("node_id", -1))
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc170 capture: match open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(1.0).timeout

	var match_screen := root.get_tree().current_scene
	if match_screen == null:
		push_error("pc170 capture: current_scene missing")
		quit(1)
		return
	var hud := match_screen.get_node_or_null("%HudLayer")
	if hud == null:
		hud = match_screen.find_child("HudLayer", true, false)
	var board := match_screen.get_node_or_null("%FlatBoardView")
	if board == null:
		board = match_screen.find_child("FlatBoardView", true, false)
	if hud == null or board == null:
		push_error("pc170 capture: HudLayer or FlatBoardView missing")
		quit(1)
		return
	if not (hud is CanvasLayer):
		push_error("pc170 capture: HudLayer is not CanvasLayer")
		quit(1)
		return
	if int(hud.layer) < 1:
		push_error("pc170 capture: HudLayer.layer expected >= 1, got %d" % int(hud.layer))
		quit(1)
		return
	## 战场与 HUD 不得同为 RootVBox 兄弟（旧同层布局）。
	if board.get_parent() == hud.get_parent() and board.get_parent().get_class() == "VBoxContainer":
		push_error("pc170 capture: board still nested with HUD in same VBox")
		quit(1)
		return

	if not _save_shot(OUT):
		quit(1)
		return
	_copy_file(OUT, ART_OUT)
	print("PC170_UI_OVERLAY_OK path=%s layer=%d" % [OUT, int(hud.layer)])
	quit(0)


func _save_shot(path: String) -> bool:
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null or img.get_width() < 8:
		push_error("pc170 capture: empty screenshot %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := img.save_png(path)
	if err != OK:
		push_error("pc170 capture: save_png failed %s" % path)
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
