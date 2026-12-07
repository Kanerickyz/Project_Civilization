extends SceneTree


func _initialize() -> void:
	var test_script: Script = load("res://scripts/game/run_session_flow_test.gd")
	var ok: bool = test_script.run_all()
	if ok:
		print("RUN_SESSION_FLOW_TEST_OK")
	quit(0 if ok else 1)
