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
	UiTheme.caption(_menu, "每关三轮，累计得分达标过关", Rect2(26, 378, 341, 32), 18, UiTheme.GOLD)
	UiTheme.caption(_menu, "翻牌靠近 21 点，停牌收分\n爆牌时投出金牌，可重发本轮", Rect2(26, 413, 341, 70), 16)
	for i in ChipRack.CAPACITY:
		UiTheme.picture(_menu, ChipThrow.GOLD, Rect2(119 + i * 52, 510, 52, 52))
	UiTheme.caption(_menu, "三关共用三枚免死金牌", Rect2(0, 565, 393, 32), 16)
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
