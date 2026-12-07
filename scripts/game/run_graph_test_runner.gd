extends SceneTree


func _initialize() -> void:
	var ok: bool = RunGraphTest.run_all()
	if ok:
		print("RUN_GRAPH_TEST_OK")
	quit(0 if ok else 1)
