extends SceneTree
## PC-114：截取 PvE 原型（买兵+部署后）。输出路径由 -- 后首参指定。


func _initialize() -> void:
	var out_path := "user://pc114_pve_prototype.png"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_path = String(args[0])
	DisplayServer.window_set_size(Vector2i(786, 1704))
	var packed: PackedScene = load("res://scenes/main/pve_prototype.tscn") as PackedScene
	if packed == null:
		push_error("pc114 capture: missing pve_prototype")
		quit(1)
		return
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await create_timer(0.4, true, false, true).timeout
	# 走一遍经营→部署，让截图可见己方与据点。
	if scene.has_method("_on_buy_pressed"):
		scene.call("_on_buy_pressed")
		scene.call("_on_buy_pressed")
		scene.call("_on_deploy_pressed")
		var match_obj = scene.get("_match")
		if match_obj != null:
			# 6×10 俯视盘：下方己方半场（y>=5）。
			match_obj.try_deploy_at(Vector2i(1, 7))
			match_obj.try_deploy_at(Vector2i(4, 7))
			scene.call("_refresh_all")
	await create_timer(0.8, true, false, true).timeout
	var img: Image = root.get_viewport().get_texture().get_image()
	var abs_path := ProjectSettings.globalize_path(out_path)
	var err := img.save_png(abs_path)
	if err != OK:
		push_error("pc114 capture: save failed %s err=%s" % [abs_path, err])
		quit(1)
		return
	print("GUI_CAPTURE_OK ", abs_path)
	quit(0)
