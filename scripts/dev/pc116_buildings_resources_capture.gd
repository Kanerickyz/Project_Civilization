extends SceneTree
## PC-116：截取建筑+资源经营后部署态。


func _initialize() -> void:
	var out_path := "user://pc116_buildings_resources.png"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_path = String(args[0])
	DisplayServer.window_set_size(Vector2i(786, 1704))
	var packed: PackedScene = load("res://scenes/main/pve_prototype.tscn") as PackedScene
	if packed == null:
		push_error("pc116 capture: missing pve_prototype")
		quit(1)
		return
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await create_timer(0.4, true, false, true).timeout
	var match_obj = scene.get("_match")
	if match_obj != null:
		# 开局金12木4：斧兵5 + 金矿4金2木 + 箭塔5金1木。
		match_obj.buy_soldier()
		match_obj.buy_mine()
		match_obj.buy_tower()
		match_obj.begin_deploy()
		match_obj.try_deploy_at(Vector2i(1, 7))
		match_obj.try_deploy_at(Vector2i(2, 8))
		match_obj.try_deploy_at(Vector2i(4, 7))
		scene.call("_refresh_all")
	await create_timer(0.8, true, false, true).timeout
	var img: Image = root.get_viewport().get_texture().get_image()
	var abs_path := ProjectSettings.globalize_path(out_path)
	var err := img.save_png(abs_path)
	if err != OK:
		push_error("pc116 capture: save failed %s err=%s" % [abs_path, err])
		quit(1)
		return
	print("GUI_CAPTURE_OK ", abs_path)
	quit(0)
