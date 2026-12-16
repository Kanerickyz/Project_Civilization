extends SceneTree
## GUI 截图：Brotato 式线性关卡列表（无分支）。
## 勿标注依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/opt/cursor/artifacts"
const MAIN_OUT := MEDIA + "/pc-168-brotato-linear-stages.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var session = root.get_node_or_null("RunSession")
	if session == null:
		push_error("pc168 capture: RunSession missing")
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(MEDIA)
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)

	session.begin_run(42)
	var err := change_scene_to_file("res://scenes/main/run_map.tscn")
	if err != OK:
		push_error("pc168 capture: run_map open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.9).timeout

	## 滚到中段，展示线性序列与关卡序号。
	var scroll := _find_graph_scroll()
	if scroll != null:
		var mid := int(maxi(scroll.get_v_scroll_bar().max_value * 0.28, 0.0))
		scroll.scroll_vertical = mid
		await process_frame
		await create_timer(0.35).timeout

	if not _save_shot(MAIN_OUT):
		quit(1)
		return
	_copy_file(MAIN_OUT, ARTIFACTS + "/pc-168-brotato-linear-stages.png")

	var graph = session.active.graph
	var node_count: int = graph.nodes.size()
	var depth: int = graph.max_col()
	var max_row: int = graph.max_row()
	var reach: Array = session.active.reachable_ids()
	print(
		"PC168_LINEAR_OK %s nodes=%d depth=%d max_row=%d reachable=%d"
		% [MAIN_OUT, node_count, depth, max_row, reach.size()]
	)
	if node_count != 18 or depth != 17 or max_row != 1 or reach.size() != 1:
		push_error(
			"pc168 capture: expected linear 18/17/1/1, got %d/%d/%d/%d"
			% [node_count, depth, max_row, reach.size()]
		)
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
		push_error("pc168 capture: empty screenshot")
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := img.save_png(path)
	if err != OK:
		push_error("pc168 capture: save failed %s" % err)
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
