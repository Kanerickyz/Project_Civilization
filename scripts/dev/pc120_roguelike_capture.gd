extends SceneTree
## GUI 截图：远征节点图。


const OUT_PATH := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-120-roguelike-aoe.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var session := root.get_node_or_null("RunSession")
	if session == null:
		push_error("pc120 capture: RunSession autoload missing")
		quit(1)
		return
	session.begin_run(120)
	var err := change_scene_to_file("res://scenes/main/run_map.tscn")
	if err != OK:
		push_error("pc120 capture: failed to open run_map (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.6).timeout
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc120 capture: no image")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OUT_PATH.get_base_dir())
	var save_err := img.save_png(OUT_PATH)
	if save_err != OK:
		push_error("pc120 capture: save failed %s" % save_err)
		quit(1)
		return
	print("PC120_CAPTURE_OK %s" % OUT_PATH)
	quit(0)
