extends Control

@onready var _menu: Control = $Menu


func _ready() -> void:
	var cards := [
		PokerCard.new(PokerCard.Suit.CLUBS, 11),
		PokerCard.new(PokerCard.Suit.HEARTS, 12),
		PokerCard.new(PokerCard.Suit.SPADES, 1),
		PokerCard.new(PokerCard.Suit.DIAMONDS, 13),
	]
	for i in cards.size():
		var paper := UiTheme.picture(_menu, CardSlotView.face(cards[i]), Rect2(48 + i * 56, 116 + absf(i - 1.5) * 21, 128, 172))
		paper.rotation_degrees = (i - 1.5) * 15
		var resting_y := paper.position.y
		paper.position.y += 55
		var motion := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		motion.tween_property(paper, "position:y", resting_y, 0.5).set_delay(0.08 * i)
	UiTheme.panel(_menu, Rect2(26, 276, 341, 225), Color("#34191a"))
	UiTheme.panel(_menu, Rect2(35, 285, 323, 78), Color("#bd4018"))
	UiTheme.caption(_menu, "翻牌闯关", Rect2(35, 285, 323, 78), 43)
	UiTheme.caption(_menu, "牌面分总和 × 已翻张数 × 奖励倍率", Rect2(26, 372, 341, 32), 16, UiTheme.GOLD)
	var rules := "共 %d 关，每关 %d 轮，停牌后累加得分\n超过 %d 点爆牌，本轮得 0 分\n累计得分达标就过关，失败可重试本关"
	UiTheme.caption(_menu, rules % [LevelCatalog.level_count(), LevelCatalog.ROUNDS_PER_LEVEL,
			BlackjackScore.BUST_LIMIT], Rect2(26, 403, 341, 88), 16)
	var reward := UiTheme.panel(_menu, Rect2(38, 521, 317, 76), Color("#203040"))
	UiTheme.caption(reward, "局间奖励 · 随机三选一", Rect2(0, 4, 317, 37), 23, UiTheme.GOLD)
	UiTheme.caption(reward, "解锁整趟强化，或查看并调整下一手", Rect2(0, 41, 317, 26), 15)
	var start := UiTheme.button(_menu, "开始闯关", Rect2(43, 627, 307, 62))
	start.pressed.connect(_start)
	start.grab_focus()
	if not OS.has_feature("web"):
		var exit := UiTheme.button(_menu, "退出", Rect2(43, 704, 307, 52), UiTheme.ACTION_RED)
		exit.pressed.connect(get_tree().quit)
	var version := str(ProjectSettings.get_setting("application/config/version"))
	UiTheme.caption(_menu, "v" + version, Rect2(0, 795, 393, 26), 14)


func _start() -> void:
	RunSession.begin_run()
	get_tree().change_scene_to_file(RunSession.MATCH_SCENE)
