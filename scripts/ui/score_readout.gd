class_name ScoreReadout
extends Control
## 每一步只接收已经揭示的分数，不预览下一步倍率或最终得分。

var _title: Label
var _left: Label
var _change: Label
var _operator: Label
var _result: Label
var _labels: Array[Label] = []
var _note: Label


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	position = Vector2(16, 635)
	size = Vector2(361, 197)
	pivot_offset = size / 2
	UiTheme.panel(self, Rect2(Vector2.ZERO, size), UiTheme.INK, Color("#7a381a"))
	UiTheme.panel(self, Rect2(3, 3, 355, 190), Color("#101e2b"), Color("#eab655"))
	_title = _caption("", Rect2(16, 10, 329, 36), 21)
	for x in [21, 340]:
		var gem := UiTheme.panel(self, Rect2(x - 4, 24, 8, 8), UiTheme.GOLD)
		gem.pivot_offset = Vector2(4, 4)
		gem.rotation = PI / 4
	_left = _window(14, Color("#066dc1"), Color("#79d5ff"))
	_change = _window(133, Color("#be3326"), Color("#ff9573"))
	_result = _window(252, Color("#613611"), UiTheme.GOLD)
	_result.add_theme_color_override("font_color", UiTheme.GOLD)
	_operator = _caption("+", Rect2(109, 76, 24, 47), 28)
	_caption("=", Rect2(228, 76, 24, 47), 28)
	_note = _caption("", Rect2(9, 147, 343, 37), 16)
	_note.add_theme_color_override("font_color", UiTheme.GOLD)
	hide()


func _caption(text: String, rect: Rect2, points: int) -> Label:
	var label := UiTheme.caption(self, text, rect, points, Color.WHITE)
	label.add_theme_constant_override("outline_size", 5 if points >= 24 else 3)
	label.add_theme_color_override("font_outline_color", Color("#101422"))
	return label


func _window(x: int, fill: Color, edge: Color) -> Label:
	UiTheme.panel(self, Rect2(x, 51, 95, 89), fill, edge)
	_labels.append(_caption("", Rect2(x, 56, 95, 24), 15))
	return _caption("", Rect2(x, 76, 95, 56), 35)


func _equation(title: String, labels: Array[String], base: int, op: String, change: int, result: int, note: String) -> void:
	_title.text = title
	for i in labels.size():
		_labels[i].text = labels[i]
	_left.text = str(base)
	_left.add_theme_font_size_override("font_size", 26 if base >= 10000 else 35)
	_operator.text = op
	_change.text = str(change)
	_result.text = str(result)
	_result.add_theme_font_size_override("font_size", 26 if result >= 10000 else 35)
	_note.text = note
	var pop := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_result, "scale", Vector2.ONE, 0.2).from(Vector2(1.12, 1.12))
	pop.tween_property(_change, "scale", Vector2.ONE, 0.2).from(Vector2(0.74, 0.74))


func begin(bust: bool) -> void:
	if bust:
		_busted("爆牌")
	else:
		_equation("逐张计分", ["牌分", "本张", "牌分小计"], 0, "+", 0, 0, "按翻开顺序累加点数")
	show()
	var intro := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	intro.tween_property(self, "scale", Vector2.ONE, 0.19).from(Vector2(0.85, 0.85))
	await intro.finished


func count_card(index: int, total: int, previous: int, points: int) -> void:
	_equation("逐张计分  ·  第 %d / %d 张" % [index + 1, total], ["牌分", "本张", "牌分小计"],
			previous, "+", 0, previous, "按翻开顺序累加点数")
	var count := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	count.tween_method(func(n: int):
		_change.text = str(n)
		_result.text = str(previous + n)
	, 0, points, 0.19)
	count.tween_interval(0.28)
	await count.finished


func multiply_cards(face_score: int, count: int, scaled: int) -> void:
	_equation("翻开 %d 张  ·  张数倍率" % count, ["牌分", "倍率", "本轮小计"],
			face_score, "×", count, scaled, "只计算已翻开的牌")


func show_chip(step: BlackjackScore.ChipStep, bust: bool) -> void:
	var name_text: String = ChipRack.TITLES[step.kind]
	var previous := step.subtotal - step.bonus
	if bust:
		_busted(name_text + "筹码  ·  作废")
	elif step.kind in ChipRack.SUIT_KINDS:
		var note := "仅%s牌分翻倍" % name_text if step.bonus else "没有对应花色，不加分"
		_equation("%s  ·  花色 ×%d" % [name_text, step.multiplier], ["牌分", "花色加分", "牌分小计"],
				previous, "+", step.bonus, step.subtotal, note)
	elif step.kind == ChipRack.Kind.COMMON:
		_equation("通用筹码  ·  加分", ["当前分", "通用加分", "本轮小计"],
				previous, "+", step.bonus, step.subtotal, "每枚通用筹码加 1 分")
	else:
		var note := "整轮得分翻倍，包含通用加分" if step.bonus else "未满足条件，得分不变"
		_equation(name_text + "  ·  整轮倍率", ["当前分", "倍率", "本轮小计"],
				previous, "×", step.multiplier, step.subtotal, note)


func _busted(title: String) -> void:
	_equation(title, ["牌分", "加成", "本手得分"], 0, "+", 0, 0,
			"原始点数超过 %d，本手不计分" % BlackjackScore.BUST_LIMIT)
