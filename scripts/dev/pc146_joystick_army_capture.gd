extends SceneTree
## GUI 截图：军队幸存者 — 虚拟摇杆控军 + 无主城。
## 勿标注 MatchController 等依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/opt/cursor/artifacts"
const MAIN_OUT := MEDIA + "/pc-146-joystick-army.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var session = root.get_node_or_null("RunSession")
	if session == null:
		push_error("pc146 capture: RunSession missing")
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(MEDIA)
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)

	session.begin_survivor()
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc146 capture: match open failed")
		quit(1)
		return
	await process_frame
	await process_frame
	var controller = _find_match_controller()
	if controller == null:
		push_error("pc146 capture: MatchController missing")
		quit(1)
		return
	if not bool(controller.state.survivor_mode):
		push_error("pc146 capture: survivor_mode false")
		quit(1)
		return
	var halls := 0
	for ent in controller.state.entities:
		if ent == null or not ent.alive:
			continue
		if ent.def != null and ent.def.kind == EntityDef.Kind.TOWN_HALL:
			halls += 1
	if halls != 0:
		push_error("pc146 capture: expected no town hall, got %d" % halls)
		quit(1)
		return
	var before: Vector2 = controller.state.player_army_centroid()
	controller.set_army_move_dir(Vector2(0.0, 1.0))
	await create_timer(0.9).timeout
	var after: Vector2 = controller.state.player_army_centroid()
	if after.y <= before.y + 0.15:
		push_error(
			"pc146 capture: army did not move with stick before=%s after=%s"
			% [str(before), str(after)]
		)
		quit(1)
		return
	controller.set_army_move_dir(Vector2.ZERO)
	var gold_before: int = int(controller.state.gold)
	var recruited: bool = controller.try_recruit_survivor(EntityDef.Kind.SPEARMAN)
	if not recruited and gold_before >= 8:
		push_error("pc146 capture: recruit spearman failed gold=%d" % gold_before)
		quit(1)
		return
	await create_timer(0.25).timeout
	var joystick = _find_named(root, "SurvivorJoystick")
	if joystick == null or not bool(joystick.visible):
		push_error("pc146 capture: SurvivorJoystick missing/hidden")
		quit(1)
		return
	var living: int = int(controller.state.count_living_player_army())
	if living < 3:
		push_error("pc146 capture: expected living army >=3, got %d" % living)
		quit(1)
		return
	if not _save_shot(MAIN_OUT):
		quit(1)
		return
	_copy_file(MAIN_OUT, ARTIFACTS + "/pc-146-joystick-army.png")
	print(
		"PC146_JOYSTICK_OK %s gold=%d kills=%d living=%d halls=%d time=%.1f before=%s after=%s"
		% [
			MAIN_OUT,
			controller.state.gold,
			controller.state.kill_count,
			living,
			halls,
			controller.state.battle_time,
			str(before),
			str(after),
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


func _find_named(from_node, target_name: String):
	var stack: Array = [from_node]
	while not stack.is_empty():
		var n = stack.pop_back()
		if n == null:
			continue
		if str(n.name) == target_name:
			return n
		for c in n.get_children():
			stack.append(c)
	return null


func _save_shot(path: String) -> bool:
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc146 capture: viewport image null")
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err := img.save_png(path)
	if err != OK:
		push_error("pc146 capture: save_png failed %s err=%d" % [path, err])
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
