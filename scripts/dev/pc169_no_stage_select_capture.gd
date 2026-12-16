extends SceneTree
## GUI 截图：主菜单开战直进第 1 关（无选关屏）；胜后可进下一关。
## 勿标注依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/opt/cursor/artifacts"
const MENU_OUT := MEDIA + "/pc-169-main-menu-no-select.png"
const STAGE1_OUT := MEDIA + "/pc-169-stage1-direct.png"
const NEXT_OUT := MEDIA + "/pc-169-auto-next-stage.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var session = root.get_node_or_null("RunSession")
	if session == null:
		push_error("pc169 capture: RunSession missing")
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(MEDIA)
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)

	## 1) 主菜单：无选关文案。
	var err := change_scene_to_file("res://scenes/main/main_menu.tscn")
	if err != OK:
		push_error("pc169 capture: main_menu open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.6).timeout
	if not _save_shot(MENU_OUT):
		quit(1)
		return
	_copy_file(MENU_OUT, ARTIFACTS + "/pc-169-main-menu-no-select.png")

	## 2) 开局直进第 1 关（模拟主菜单开始远征）。
	session.begin_run(169)
	if not session.enter_first_battle():
		push_error("pc169 capture: enter_first_battle failed")
		quit(1)
		return
	var first_cfg: Dictionary = session.take_pending_battle_config()
	var first_id := int(first_cfg.get("node_id", -1))
	## take 会清 pending；重新挂上以便 match 读取。
	session.pending_node_id = first_id
	err = change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc169 capture: match open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.9).timeout
	if not _save_shot(STAGE1_OUT):
		quit(1)
		return
	_copy_file(STAGE1_OUT, ARTIFACTS + "/pc-169-stage1-direct.png")

	## 3) 胜后 enter_next → 再进 match，证明无回选关屏。
	var army := [
		{"kind": 0, "cell_x": 2, "cell_y": 0, "hp": 20},
	]
	session.complete_pending_battle(true, 50, 50, 50, 1, "", army)
	if not session.enter_next_battle():
		push_error("pc169 capture: enter_next_battle failed")
		quit(1)
		return
	var next_cfg: Dictionary = session.take_pending_battle_config()
	var next_id := int(next_cfg.get("node_id", -1))
	if next_id < 0 or next_id == first_id:
		push_error("pc169 capture: next stage id invalid %d after %d" % [next_id, first_id])
		quit(1)
		return
	session.pending_node_id = next_id
	err = change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc169 capture: next match open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.9).timeout
	if not _save_shot(NEXT_OUT):
		quit(1)
		return
	_copy_file(NEXT_OUT, ARTIFACTS + "/pc-169-auto-next-stage.png")

	print(
		"PC169_NO_SELECT_OK menu=%s stage1=%s next=%s first=%d next=%d"
		% [MENU_OUT, STAGE1_OUT, NEXT_OUT, first_id, next_id]
	)
	quit(0)


func _save_shot(path: String) -> bool:
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null or img.get_width() < 8:
		push_error("pc169 capture: empty screenshot %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := img.save_png(path)
	if err != OK:
		push_error("pc169 capture: save failed %s %s" % [path, err])
		return false
	return true


func _copy_file(src: String, dst: String) -> void:
	var bytes := FileAccess.get_file_as_bytes(src)
	if bytes.is_empty():
		return
	var f := FileAccess.open(dst, FileAccess.WRITE)
	if f != null:
		f.store_buffer(bytes)
		f.close()
