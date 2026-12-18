extends SceneTree
## GUI 截图：主菜单 + 关卡翻牌台。
## 勿标注依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/opt/cursor/artifacts"
const MENU_OUT := MEDIA + "/pc-173-poker-menu.png"
const MATCH_OUT := MEDIA + "/pc-173-poker-match.png"
const FLIP_OUT := MEDIA + "/pc-173-poker-match-flipped.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var session = root.get_node_or_null("RunSession")
	if session == null:
		push_error("poker capture: RunSession missing")
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(MEDIA)
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.artifacts/gui"))

	var err := change_scene_to_file("res://scenes/main/main_menu.tscn")
	if err != OK:
		push_error("poker capture: main_menu open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.6).timeout
	if not _save_shot(MENU_OUT):
		quit(1)
		return
	_copy_file(MENU_OUT, ARTIFACTS + "/pc-173-poker-menu.png")
	_copy_file(MENU_OUT, ProjectSettings.globalize_path("res://.artifacts/gui/poker_menu.png"))

	session.begin_run(173)
	err = change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("poker capture: match open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.8).timeout
	if not _save_shot(MATCH_OUT):
		quit(1)
		return
	_copy_file(MATCH_OUT, ARTIFACTS + "/pc-173-poker-match.png")
	_copy_file(MATCH_OUT, ProjectSettings.globalize_path("res://.artifacts/gui/poker_match.png"))

	var screen = current_scene
	if screen != null and screen.has_method("_on_slot_pressed"):
		for i in [0, 1, 4]:
			screen.call("_on_slot_pressed", i)
			await create_timer(0.28).timeout
		await create_timer(0.4).timeout
	if not _save_shot(FLIP_OUT):
		quit(1)
		return
	_copy_file(FLIP_OUT, ARTIFACTS + "/pc-173-poker-match-flipped.png")
	_copy_file(FLIP_OUT, ProjectSettings.globalize_path("res://.artifacts/gui/poker_match_flipped.png"))

	print("POKER_FLIP_CAPTURE_OK")
	quit(0)


func _save_shot(path: String) -> bool:
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("poker capture: no image for %s" % path)
		return false
	var err := img.save_png(path)
	if err != OK:
		push_error("poker capture: save failed %s err=%s" % [path, str(err)])
		return false
	print("saved %s" % path)
	return true


func _copy_file(src: String, dst: String) -> void:
	var abs_src := ProjectSettings.globalize_path(src) if src.begins_with("res://") else src
	var abs_dst := ProjectSettings.globalize_path(dst) if dst.begins_with("res://") else dst
	DirAccess.make_dir_recursive_absolute(abs_dst.get_base_dir())
	var err := DirAccess.copy_absolute(abs_src, abs_dst)
	if err != OK:
		push_warning("poker capture: copy %s -> %s failed (%s)" % [abs_src, abs_dst, str(err)])
