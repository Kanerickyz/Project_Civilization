extends SceneTree
## GUI 截图：远征节点图层数/规模翻倍（约 18 列）。
## 勿标注依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/opt/cursor/artifacts"
const MAIN_OUT := MEDIA + "/pc-135-double-map-nodes.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var session = root.get_node_or_null("RunSession")
	if session == null:
		push_error("pc135 capture: RunSession missing")
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(MEDIA)
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)

	session.begin_run(42)
	var err := change_scene_to_file("res://scenes/main/run_map.tscn")
	if err != OK:
		push_error("pc135 capture: run_map open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.9).timeout

	## 滚到中段，展示加长后的多层节点。
	var scroll := _find_graph_scroll()
	if scroll != null:
		var mid := int(maxi(scroll.get_v_scroll_bar().max_value * 0.35, 0.0))
		scroll.scroll_vertical = mid
		await process_frame
		await create_timer(0.35).timeout

	if not _save_shot(MAIN_OUT):
		quit(1)
		return
	_copy_file(MAIN_OUT, ARTIFACTS + "/pc-135-double-map-nodes.png")

	var node_count: int = session.active.graph.nodes.size()
	var depth: int = session.active.graph.max_col()
	print("PC135_MAP_OK %s nodes=%d depth=%d" % [MAIN_OUT, node_count, depth])
	if node_count < 28 or depth < 16:
		push_error("pc135 capture: expected doubled map, got nodes=%d depth=%d" % [node_count, depth])
		quit(1)
		return
	quit(0)


func _find_graph_scroll() -> ScrollContainer:
	var root_node := root.get_child(root.get_child_count() - 1)
	return _find_named(root_node, "GraphScroll") as ScrollContainer


func _find_named(n: Node, wanted: String) -> Node:
	if n.name == wanted:
		return n
	for child in n.get_children():
		var found := _find_named(child, wanted)
		if found != null:
			return found
	return null


func _save_shot(path: String) -> bool:
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null or img.get_width() < 8:
		push_error("pc135 capture: empty screenshot")
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := img.save_png(path)
	if err != OK:
		push_error("pc135 capture: save failed %s (%s)" % [path, err])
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
