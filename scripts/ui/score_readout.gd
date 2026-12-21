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
	position = Vector2(16, 625)
	size = Vector2(361, 133)
	pivot_offset = size / 2
	UiTheme.panel(self, Rect2(Vector2.ZERO, size), UiTheme.INK, Color("#7a381a"))
	UiTheme.panel(self, Rect2(3, 3, 355, 126), Color("#101e2b"), Color("#eab655"))
	_title = _caption("", Rect2(16, 5, 329, 29), 20)
	for x in [21, 340]:
		var gem := UiTheme.panel(self, Rect2(x - 4, 16, 8, 8), UiTheme.GOLD)
		gem.pivot_offset = Vector2(4, 4)
		gem.rotation = PI / 4
	_left = _window(14, Color("#066dc1"), Color("#79d5ff"))
	_change = _window(133, Color("#be3326"), Color("#ff9573"))
	_result = _window(252, Color("#613611"), UiTheme.GOLD)
	_result.add_theme_color_override("font_color", UiTheme.GOLD)
	_operator = _caption("+", Rect2(109, 53, 24, 41), 25)
	_caption("=", Rect2(228, 53, 24, 41), 25)
	_note = _caption("", Rect2(9, 101, 343, 25), 14)
	_note.add_theme_color_override("font_color", UiTheme.GOLD)
	hide()


func _caption(text: String, rect: Rect2, points: int) -> Label:
	var label := UiTheme.caption(self, text, rect, points, Color.WHITE)
	label.add_theme_constant_override("outline_size", 5 if points >= 24 else 3)
	label.add_theme_color_override("font_outline_color", Color("#101422"))
	return label


func _window(x: int, fill: Color, edge: Color) -> Label:
	UiTheme.panel(self, Rect2(x, 36, 95, 63), fill, edge)
	_labels.append(_caption("", Rect2(x, 38, 95, 20), 14))
	return _caption("", Rect2(x, 55, 95, 39), 31)


func _equation(title: String, labels: Array[String], base: String, op: String, change: String, result: String, note: String) -> void:
	_title.text = title
	for i in labels.size():
		_labels[i].text = labels[i]
	_left.text = base
	_left.add_theme_font_size_override("font_size", _number_size(base))
	_operator.text = op
	_change.text = change
	_result.text = result
	_result.add_theme_font_size_override("font_size", _number_size(result))
	_note.text = note
	var pop := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_result, "scale", Vector2.ONE, 0.2).from(Vector2(1.12, 1.12))
	pop.tween_property(_change, "scale", Vector2.ONE, 0.2).from(Vector2(0.74, 0.74))


static func _number_size(text: String) -> int:
	return mini(31, floori(155.0 / maxi(1, text.length())))


func begin(tally: BlackjackScore) -> void:
	if tally.is_bust():
		_equation("爆牌", ["爆牌点数", "爆牌线", "本轮得分"], str(tally.points), ">", str(tally.limit), "0", "超过爆牌线，本轮不计分")
	else:
		_equation("逐张计分", ["牌分", "本张", "牌分小计"], "0", "+", "0", "0", "按翻开顺序累加点数")
	show()
	var intro := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	intro.tween_property(self, "scale", Vector2.ONE, 0.19).from(Vector2(0.85, 0.85))
	await intro.finished


func count_card(index: int, total: int, previous: int, points: int, bonus_tenths: int) -> void:
	var subtotal := BlackjackScore.display_tenths(previous)
	var scored_tenths := points * 10 + bonus_tenths
	var note := "按翻开顺序累加点数"
	if bonus_tenths > 0:
		note = "邻位附魔 ×1.2：%d + %s = %s" % [
			points, BlackjackScore.display_tenths(bonus_tenths), BlackjackScore.display_tenths(scored_tenths)
		]
	_equation("逐张计分  ·  第 %d / %d 张" % [index + 1, total], ["牌分", "本张", "牌分小计"],
			subtotal, "+", "0", subtotal, note)
	var count := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	count.tween_method(func(n: int):
		_change.text = BlackjackScore.display_tenths(n) if bonus_tenths > 0 else str(n)
		_result.text = BlackjackScore.display_tenths(previous + (n if bonus_tenths > 0 else n * 10))
	, 0, scored_tenths if bonus_tenths > 0 else points, 0.19)
	count.tween_interval(0.62 if bonus_tenths > 0 else 0.28)
	await count.finished


func multiply_cards(tally: BlackjackScore) -> void:
	var note := "只计算已翻开的牌"
	if tally.bonus_tenths > 0:
		note = "邻位附魔  +%s  ·  已计入牌分" % BlackjackScore.display_tenths(tally.bonus_tenths)
	elif tally.points != tally.face_points:
		note = "爆牌点 %d  ·  减点附魔牌分仍按正值计" % tally.points
	_equation("翻开 %d 张  ·  张数倍率" % tally.card_count, ["牌分", "倍率", "本轮小计"],
			BlackjackScore.display_tenths(tally.card_total_tenths()), "×", str(tally.card_count),
			BlackjackScore.display_units(tally.base_score_units), note)


func show_multiplier(step: BlackjackScore.MultiplierStep) -> void:
	_equation(RoundRewards.title(step.kind), ["倍率前", "倍率", "本轮小计"],
			BlackjackScore.display_units(step.before_units), "×", String.num(float(step.tenths) / 10.0, 1),
			BlackjackScore.display_units(step.after_units), RoundRewards.CONDITIONS[step.kind])
