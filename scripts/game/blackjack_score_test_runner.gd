extends SceneTree


func _initialize() -> void:
	var script: Script = load("res://scripts/game/blackjack_score_test.gd")
	var ok: bool = script.run_all()
	if ok:
		print("BLACKJACK_SCORE_TEST_OK")
	quit(0 if ok else 1)
