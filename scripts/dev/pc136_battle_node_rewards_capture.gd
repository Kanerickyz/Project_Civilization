extends SceneTree
## GUI 截图：节点图全部战斗节点，按钮可见差异化通关收益。
## 勿标注依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/opt/cursor/artifacts"
const OUT := MEDIA + "/pc-136-battle-node-rewards.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var session = root.get_node_or_null("RunSession")
	if session == null:
		push_error("pc136 capture: RunSession missing")
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(MEDIA)
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)

	session.begin_run(42)
	var graph = session.active.graph
	var economy_count := 0
	var reward_profiles := {}
	for node in graph.nodes:
		if int(node.type) == 1: # ECONOMY
			economy_count += 1
		if node.is_battle():
			var key := "%d/%d/%d" % [node.reward_food, node.reward_gold, node.reward_wood]
			reward_profiles[key] = true
	if economy_count > 0:
		push_error("pc136 capture: unexpected economy nodes=%d" % economy_count)
		quit(1)
		return
	if reward_profiles.size() < 3:
		push_error("pc136 capture: rewards not differentiated")
		quit(1)
		return

	var err := change_scene_to_file("res://scenes/main/run_map.tscn")
	if err != OK:
		push_error("pc136 capture: run_map open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(1.0).timeout
	await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc136 capture: null image")
		quit(1)
		return
	var save_err := img.save_png(OUT)
	if save_err != OK:
		push_error("pc136 capture: save failed %s err=%d" % [OUT, save_err])
		quit(1)
		return
	if not _copy_file(OUT, ARTIFACTS + "/pc-136-battle-node-rewards.png"):
		push_error("pc136 capture: artifact copy failed")
		quit(1)
		return
	print(
		"PC136_MAP_OK %s nodes=%d profiles=%d seed=42"
		% [OUT, graph.nodes.size(), reward_profiles.size()]
	)
	quit(0)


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
