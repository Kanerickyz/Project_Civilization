extends SceneTree


func _initialize() -> void:
	var ok: bool = MatchGoalTest.run_all()
	if ok:
		print("MATCH_GOAL_TEST_OK")
	quit(0 if ok else 1)
