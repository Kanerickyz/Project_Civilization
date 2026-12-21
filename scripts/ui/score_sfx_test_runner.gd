extends SceneTree
## 驱动真实对局与计分动画，验证音序与显示、入账和离场一致。

const SCORE_SEED := 50
const BUST_SEED := 0
const Kind := RoundRewards.Kind
const MATCH := "res://scenes/main/match.tscn"
const MENU := "res://scenes/main/main_menu.tscn"

var _failed := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(25.0).timeout.connect(func():
		push_error("ScoreSfxTest: animations did not complete")
		quit(1)
	)
	var session = root.get_node("RunSession")
	session.begin_run(SCORE_SEED)
	var game: FlipMatch = session.game
	game.rewards.claim(-2, Kind.FLUSH)
	game.rewards.claim(-1, Kind.STRAIGHT)
	game.rewards.claim(0, Kind.SORT_RANK) # 已领奖的节点会跳过选择，立即推进。
	change_scene_to_file(MATCH)
	await scene_changed
	var table = current_scene
	var audio = table._score_sfx
	_check(not audio.playing and audio.bus == &"Master" and audio.max_polyphony == 1,
			"preview is silent and settlement shares the monophonic master route")
	await _wait_for_play(table)
	for slot in [8, 0, 6, 7]: # 2♥、3♥、4♥、5♥ → 同花和顺子。
		table._on_slot_pressed(slot)
		_check(not audio.playing, "flips do not start a settlement cue")
		await _wait_for_play(table)

	var titles: Array[String] = []
	for card in range(1, 5):
		titles.append("逐张计分  ·  第 %d / 4 张" % card)
	titles.append_array(["翻开 4 张  ·  张数倍率", RoundRewards.title(Kind.FLUSH), RoundRewards.title(Kind.STRAIGHT)])
	table._resolve_round()
	_check(not audio.playing and game.round_scores.is_empty(), "intro does not cue or credit")
	var readout: ScoreReadout = table._score_readout
	var previous_title := readout._title.text
	var pitches: Array[float] = []
	while not table._next.visible:
		await process_frame
		if table._next.visible or readout._title.text == previous_title:
			continue
		previous_title = readout._title.text
		var beat := pitches.size()
		_check(beat < titles.size() and titles[beat] == previous_title, "the expected reveal is on screen")
		_check(game.round_scores.is_empty(), "each cue is selected before banking")
		_check(audio.stream == (audio._card if beat < 4 else audio._multiplier), "card and multiplier cues differ")
		_check(audio.pitch_scale > pitches[-1] if beat > 0 else is_equal_approx(audio.pitch_scale, 1.0),
				"pitch starts at the base and rises on each beat")
		pitches.append(audio.pitch_scale)

	_check(pitches.size() == titles.size(), "four card notes and three multiplier notes")
	_check(game.round_scores == [151] and audio.stream == audio._credit,
			"the distinct closing cue plays on the true 151 point receipt")
	table._advance()
	_check(not audio.playing and game.phase == FlipMatch.Phase.PREVIEWING,
			"advancing immediately cuts off any credit tail")
	await _wait_for_play(table)
	table._on_slot_pressed(0)
	await _wait_for_play(table)
	table._resolve_round()
	while not readout._title.text.begins_with("逐张计分  ·"):
		await process_frame
	_check(audio.stream == audio._card and is_equal_approx(audio.pitch_scale, 1.0),
			"the same table starts the next hand at the base pitch")
	table._return_to_menu()
	_check(not audio.playing, "leaving interrupts a note immediately")
	await scene_changed
	_check(not is_instance_valid(audio) and game.round_scores == [151],
			"unloading frees the voice and an interrupted settlement cannot bank")

	session.begin_run(BUST_SEED)
	change_scene_to_file(MATCH)
	await scene_changed
	table = current_scene
	audio = table._score_sfx
	await _wait_for_play(table)
	for slot in [4, 5]:
		table._on_slot_pressed(slot)
		await _wait_for_play(table)
	table._on_slot_pressed(8) # 10♥、J♥、Q♥ → 爆牌。
	while not table._next.visible:
		_check(not audio.playing and audio.stream == null, "busting never plays or selects a settlement cue")
		await process_frame
	_check(table._match.round_scores == [0] and not audio.playing and audio.stream == null,
			"busting banks zero without a closing cue")
	audio.play_multiplier(LevelCatalog.GRID_SIZE, 6)
	var capped: float = audio.pitch_scale
	audio.play_multiplier(LevelCatalog.GRID_SIZE, 5)
	_check(is_equal_approx(capped, audio.pitch_scale) and capped < 2.6, "late multiplier pitches cap safely")
	audio.stop()
	await create_timer(0.20).timeout # 让音频线程处理停止请求后再退出运行器。

	if not _failed:
		print("SCORE_SFX_TEST_OK: card/multiplier pitch scales ", pitches)
	quit(1 if _failed else 0)


func _wait_for_play(table: Control) -> void:
	while table._busy:
		await process_frame


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failed = true
		push_error("ScoreSfxTest: " + description)
