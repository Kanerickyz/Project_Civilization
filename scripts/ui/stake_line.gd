class_name StakeLine
extends Control
## 按落桌顺序陈列押注。只回放计分明细，不改余额、分数或回合阶段。

signal chip_popped(step: BlackjackScore.ChipStep)
signal card_counted(index: int, points: int)

const CENTER := Vector2(196.5, 607)
const HALF := Vector2(21, 21)

var _chips: Array[TextureRect] = []
var _bar: Panel
var _effect: Label
var _running: Label
var _burst: Label
var _tick := AudioStreamPlayer.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_bar = UiTheme.panel(self, Rect2(17, 656, 359, 60))
	_bar.pivot_offset = _bar.size / 2
	UiTheme.panel(_bar, Rect2(6, 6, 157, 48), Color("#8f2b21"), Color("#ef7648"))
	_effect = UiTheme.caption(_bar, "", Rect2(6, 6, 157, 48), 21)
	_running = UiTheme.caption(_bar, "", Rect2(164, 6, 188, 48), 24, UiTheme.SCORE_BLUE)
	_bar.hide()
	_burst = UiTheme.caption(self, "", Rect2(0, 0, 106, 48), 31, UiTheme.GOLD)
	_burst.add_theme_color_override("font_outline_color", UiTheme.INK)
	_burst.add_theme_constant_override("outline_size", 9)
	_burst.z_index = 3
	_burst.hide()
	_tick.stream = ChipThrow.CLINK
	_tick.volume_db = -8.0
	add_child(_tick)


func place(kind: int, center: Vector2, angle: float) -> void:
	var chip := UiTheme.picture(self, ChipThrow.texture_for(kind), Rect2(center - HALF, HALF * 2))
	chip.rotation = wrapf(angle, -PI, PI)
	chip.scale = ChipThrow.HALF / HALF
	_chips.append(chip)
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in _chips.size():
		var offset := 49.0 * (i - (_chips.size() - 1) / 2.0)
		tween.tween_property(_chips[i], "position", CENTER - HALF + Vector2(offset, 0), 0.24)
	tween.tween_property(chip, "rotation", 0.0, 0.24)
	tween.tween_property(chip, "scale", Vector2.ONE, 0.24)


func resolve(tally: BlackjackScore, tray: ChipThrow) -> void:
	var bust := BlackjackScore.is_bust(tally.points)
	_effect.text = "爆牌" if bust else "逐张计分"
	_running.text = "本轮  0 分"
	_running.add_theme_color_override("font_color", UiTheme.RED if bust else UiTheme.SCORE_BLUE)
	_bar.scale = Vector2(0.75, 0.75)
	_bar.show()
	var intro := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	intro.tween_property(_bar, "scale", Vector2.ONE, 0.19)
	await intro.finished
	if not bust:
		var running := 0
		for i in tally.card_points.size():
			var points := tally.card_points[i]
			card_counted.emit(i, points)
			_effect.text = "第 %d 张   +%d" % [i + 1, points]
			_tick.pitch_scale = 0.90 + i * 0.07
			_tick.play()
			var count := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			count.tween_method(func(n: int): _running.text = "牌面  %d 分" % n, running, running + points, 0.19)
			count.parallel().tween_property(_running, "scale", Vector2.ONE, 0.19).from(Vector2(1.12, 1.12))
			count.tween_interval(0.24)
			await count.finished
			running += points
		for i in tally.steps.size():
			if tally.steps[i].kind in ChipRack.SUIT_KINDS:
				await _pop_chip(i, tally.steps[i], false)
		await _multiply_cards(tally)
		for i in tally.steps.size():
			if tally.steps[i].kind == ChipRack.Kind.COMMON:
				await _pop_chip(i, tally.steps[i], false)
		for i in tally.steps.size():
			if tally.steps[i].kind == ChipRack.Kind.PAIR or tally.steps[i].kind in ChipRack.SINGLE_SUITS:
				await _pop_chip(i, tally.steps[i], false)
		if not _chips.is_empty():
			await _return_chips(tally.steps, tray)
	else:
		for i in tally.steps.size():
			await _pop_chip(i, tally.steps[i], true)
	for chip in _chips:
		chip.queue_free()
	_chips.clear()
	_bar.hide()


func _multiply_cards(tally: BlackjackScore) -> void:
	_effect.text = "%d 分 × %d 张" % [tally.face_score, tally.card_count]
	_running.text = "本轮  %d 分" % tally.scaled_score
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_effect, "scale", Vector2.ONE, 0.22).from(Vector2(0.65, 0.65))
	tween.parallel().tween_property(_running, "scale", Vector2.ONE, 0.22).from(Vector2(1.16, 1.16))
	tween.parallel().tween_property(_running, "rotation", 0.0, 0.22).from(-0.08)
	tween.tween_interval(0.30)
	await tween.finished


func _pop_chip(index: int, step: BlackjackScore.ChipStep, bust: bool) -> void:
	var chip := _chips[index]
	var home := chip.position
	var tilt := -0.14 if index % 2 == 0 else 0.14
	var modifier := "+1" if step.kind == ChipRack.Kind.COMMON else "×%d" % step.multiplier
	_effect.text = "%s  %s" % [ChipRack.TITLES[step.kind], modifier]
	var stage := "牌面" if not bust and step.kind in ChipRack.SUIT_KINDS else "本轮"
	_running.text = "%s  %d 分" % [stage, step.subtotal]
	_burst.text = "作废" if bust else ("+%d" % step.bonus if step.bonus else "未中")
	if not bust and step.multiplier == 2 and step.kind not in ChipRack.SUIT_KINDS:
		_burst.text = "×2"
	if bust:
		_effect.text = ChipRack.TITLES[step.kind] + "  失去"
	_burst.add_theme_color_override("font_color", UiTheme.RED if bust else UiTheme.GOLD)
	_burst.position = Vector2(clampf(home.x + HALF.x, 55, 338) - 53, home.y - 58)
	_burst.rotation = tilt
	_burst.scale = Vector2(0.45, 0.45)
	_burst.show()
	_tick.pitch_scale = 0.82 if bust else 1.0 + 0.09 * index
	_tick.play()
	chip.z_index = 2
	chip_popped.emit(step)
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(chip, "position:y", home.y - 17, 0.13)
	tween.parallel().tween_property(chip, "scale", Vector2(1.32, 1.32), 0.13)
	tween.parallel().tween_property(chip, "rotation", tilt * 2, 0.13)
	tween.parallel().tween_property(_burst, "position:y", home.y - 88, 0.19)
	tween.parallel().tween_property(_burst, "scale", Vector2.ONE, 0.14)
	tween.parallel().tween_property(_running, "scale", Vector2.ONE, 0.18).from(Vector2(1.14, 1.14))
	tween.parallel().tween_property(_effect, "rotation", 0.0, 0.18).from(tilt)
	tween.tween_interval(0.12)
	tween.tween_property(chip, "position:y", home.y + (22 if bust else 0), 0.14)
	tween.parallel().tween_property(chip, "scale", Vector2.ZERO if bust else Vector2.ONE, 0.14)
	tween.parallel().tween_property(chip, "rotation", 0.0, 0.14)
	tween.parallel().tween_property(_burst, "scale", Vector2.ZERO, 0.10).set_trans(Tween.TRANS_QUAD)
	await tween.finished
	_burst.hide()
	chip.z_index = 0


func _return_chips(steps: Array[BlackjackScore.ChipStep], tray: ChipThrow) -> void:
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for i in _chips.size():
		var end := tray.tray_center(steps[i].kind) - HALF
		_chips[i].z_index = 2
		tween.tween_property(_chips[i], "position", end, 0.21).set_delay(0.035 * i)
		tween.tween_property(_chips[i], "rotation", PI, 0.21).set_delay(0.035 * i)
	await tween.finished
