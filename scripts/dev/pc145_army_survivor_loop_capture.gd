extends SceneTree
## GUI 截图：军队幸存者 — 连续刷怪 + 金币招兵栏。
## 勿标注 MatchController 等依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/opt/cursor/artifacts"
const MAIN_OUT := MEDIA + "/pc-145-army-survivor-loop.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var session = root.get_node_or_null("RunSession")
	if session == null:
		push_error("pc145 capture: RunSession missing")
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(MEDIA)
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)

	session.begin_survivor()
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc145 capture: match open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	var controller = _find_match_controller()
	if controller == null:
		push_error("pc145 capture: MatchController missing")
		quit(1)
		return
	if not bool(controller.state.survivor_mode):
		push_error("pc145 capture: survivor_mode false")
		quit(1)
		return
	## 推进一小段战斗让刷怪与击杀金可见，并招一兵证明循环。
	await create_timer(1.6).timeout
	var gold_before: int = int(controller.state.gold)
	var recruited: bool = controller.try_recruit_survivor(EntityDef.Kind.SPEARMAN)
	if not recruited and gold_before >= 8:
		push_error("pc145 capture: recruit spearman failed gold=%d" % gold_before)
		quit(1)
		return
	await create_timer(0.35).timeout
	var enemies: int = 0
	for ent in controller.state.entities:
		if ent == null or not ent.alive:
			continue
		if ent.faction == MatchState.Faction.ENEMY and ent.def != null and not ent.def.is_building:
			enemies += 1
	if enemies < 2:
		push_error("pc145 capture: expected continuous enemies, got %d" % enemies)
		quit(1)
		return
	if not _save_shot(MAIN_OUT):
		quit(1)
		return
	_copy_file(MAIN_OUT, ARTIFACTS + "/pc-145-army-survivor-loop.png")
	print(
		"PC145_SURVIVOR_OK %s gold=%d kills=%d enemies=%d pop=%d time=%.1f"
		% [
			MAIN_OUT,
			controller.state.gold,
			controller.state.kill_count,
			enemies,
			controller.state.population,
			controller.state.battle_time,
		]
	)
	quit(0)


func _find_match_controller():
	var stack: Array = [root]
	while not stack.is_empty():
		var n = stack.pop_back()
		if n == null:
			continue
		if n.get_script() != null:
			var path := str(n.get_script().resource_path)
			if path.ends_with("match_controller.gd"):
				return n
		for c in n.get_children():
			stack.append(c)
	return null


func _save_shot(path: String) -> bool:
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc145 capture: viewport image null")
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := img.save_png(path)
	if err != OK:
		push_error("pc145 capture: save_png failed %s err=%d" % [path, err])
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
