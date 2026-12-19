class_name ChipThrow
extends Control
## 仅负责拿取、投掷与落点。只有真实落桌且命中时，才通知对局尝试扣除。

signal handling_changed(busy: bool)
signal released(on_target: bool)
signal landed(kind: int, center: Vector2, angle: float)

const COMMON := preload("res://assets/poker/gold.png")
const SUITS := preload("res://assets/poker/suit_chips.png")
const TRAY := preload("res://assets/poker/tray.png")
const CLINK := preload("res://assets/poker/clink.wav")
const TRAY_POS := Vector2(16, 726)
const HALF := Vector2(25, 25)
const COMPACT_SCALE := 0.56
const COMPACT_CELL := Vector2(58, 44)
const MOUSE := -1
const RELEASED := -2

var enabled := false
var target: Rect2
var _tokens: Array[TextureRect] = []
var _shadow: Panel
var _sound: AudioStreamPlayer
var _counts: Array[Label] = []
var _rescue_count: Label
var _special_title: Label
var _special_hint: Label
var _specials: Array[int] = []
var _available: Array[bool] = []
var _selected := -1
var _pointer := RELEASED
var _grab_offset: Vector2
var _last_point: Vector2
var _last_time: int
var _velocity: Vector2


static func texture_for(kind: int) -> Texture2D:
	if kind == ChipRack.Kind.COMMON:
		return COMMON
	var texture := AtlasTexture.new()
	texture.atlas = SUITS
	var side := SUITS.get_height()
	texture.region = Rect2((kind - 1) * side, 0, side, side)
	texture.filter_clip = true
	return texture


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	UiTheme.picture(self, TRAY, Rect2(TRAY_POS, Vector2(361, 105)))
	_rescue_count = UiTheme.caption(self, "", Rect2(24, 734, 101, 20), 12, UiTheme.GOLD)
	_special_title = UiTheme.caption(self, "特殊筹码", Rect2(130, 734, 239, 20), 13, UiTheme.SCORE_BLUE)
	_special_hint = UiTheme.caption(self, "过关后可在商店购买\n花色加成、换色或整轮翻倍", Rect2(130, 755, 239, 59), 14)
	_shadow = UiTheme.panel(self, Rect2(0, 0, 46, 46), Color.BLACK, Color.BLACK)
	_shadow.add_theme_stylebox_override("panel", UiTheme.frame(Color.BLACK, Color.BLACK, 23))
	_shadow.pivot_offset = Vector2(23, 23)
	_shadow.hide()
	for kind in ChipRack.Kind.size():
		_tokens.append(UiTheme.picture(self, texture_for(kind), Rect2(Vector2.ZERO, HALF * 2)))
		_counts.append(UiTheme.caption(self, "", Rect2(0, 798, 78, 20), 13))
		_available.append(false)
	_sound = AudioStreamPlayer.new()
	_sound.stream = CLINK
	_sound.volume_db = -5.0
	add_child(_sound)


## 每次发牌时排一次槽，投完最后一枚也保留原位，方便回收。
func arrange(game: FlipMatch) -> void:
	_specials.clear()
	for kind in range(1, ChipRack.Kind.size()):
		if game.chips.count(kind):
			_specials.append(kind)
	_special_hint.visible = _specials.is_empty()
	_special_title.visible = _specials.size() <= 3
	for kind in _tokens.size():
		var present := kind == ChipRack.Kind.COMMON or kind in _specials
		_tokens[kind].visible = present
		_counts[kind].visible = present
		if present:
			var center := tray_center(kind)
			var compact := _compact(kind)
			_tokens[kind].position = center - HALF
			_tokens[kind].scale = Vector2.ONE * (COMPACT_SCALE if compact else 1.0)
			_counts[kind].add_theme_font_size_override("font_size", 11 if compact else 13)
			_counts[kind].size = Vector2(58, 14) if compact else Vector2(78, 20)
			_counts[kind].position = center + (Vector2(-29, 12) if compact else Vector2(-39, 22))
	refresh(game)


func refresh(game: FlipMatch) -> void:
	_rescue_count.text = "救场剩 %d 次" % game.chips.rescues_left
	var rescue := game.phase == FlipMatch.Phase.BUST_CHOICE
	for kind in _tokens.size():
		var amount := game.chips.count(kind)
		_counts[kind].text = "%s ×%d" % [ChipRack.TITLES[kind], amount]
		_available[kind] = (kind == ChipRack.Kind.COMMON and game.chips.can_rescue()) if rescue else game.can_stake(kind)
		_tokens[kind].modulate.a = 0.25 if amount == 0 else 1.0
		_counts[kind].modulate.a = 0.65 if amount == 0 else 1.0


func has_available_chip() -> bool:
	return _available.has(true)


func tray_center(kind: int) -> Vector2:
	if _compact(kind):
		# 10 枚起步后最多能持有 7 种特殊筹码；分两排，各自居中。
		var index := _specials.find(kind)
		var columns := ceili(_specials.size() / 2.0)
		var row := 0 if index < columns else 1
		var row_size := columns if row == 0 else _specials.size() - columns
		var dx := (index % columns - (row_size - 1) / 2.0) * COMPACT_CELL.x
		return TRAY_POS + Vector2(233.5 + dx, 22 + row * COMPACT_CELL.y)
	var x := 58.0
	if kind != ChipRack.Kind.COMMON:
		x = 233.5 + (_specials.find(kind) - (_specials.size() - 1) / 2.0) * 78
	return TRAY_POS + Vector2(x, 50)


func _compact(kind: int) -> bool:
	return kind != ChipRack.Kind.COMMON and _specials.size() > 3


func play_reward(amount: int, final_balance: int) -> void:
	var common := ChipRack.Kind.COMMON
	var destination := tray_center(common)
	for i in amount:
		var coin := UiTheme.picture(self, COMMON, Rect2(172, 105, 50, 50))
		coin.z_index = 4
		var fly := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fly.tween_method(func(t: float):
			var center := Vector2(197, 130).lerp(destination, t)
			coin.position = center - HALF + Vector2(90 * sin(t * PI), 0)
			coin.scale = Vector2.ONE * (1.0 + 0.6 * sin(t * PI))
			coin.rotation = t * TAU
		, 0.0, 1.0, 0.42)
		await fly.finished
		coin.queue_free()
		_sound.play()
		_tokens[common].modulate.a = 1
		_counts[common].modulate.a = 1
		_counts[common].text = "通用 ×%d" % (final_balance - amount + i + 1)
		var jump := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		for view in [_tokens[common], _counts[common]]:
			jump.tween_property(view, "scale", Vector2.ONE, 0.22).from(Vector2(1.32, 1.32))
		await jump.finished


func _input(event: InputEvent) -> void:
	if not enabled or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer_event(MOUSE, event.position, event.pressed, not event.pressed, event.canceled)
	elif event is InputEventMouseMotion and _pointer == MOUSE:
		_pointer_event(MOUSE, event.position, false, false, false)
	elif event is InputEventScreenTouch:
		_pointer_event(event.index, event.position, event.pressed, not event.pressed, event.canceled)
	elif event is InputEventScreenDrag and event.index == _pointer:
		_pointer_event(event.index, event.position, false, false, false)


func _pointer_event(id: int, pos: Vector2, down: bool, up: bool, canceled: bool) -> void:
	var point := get_global_transform_with_canvas().affine_inverse() * pos
	if down and _selected < 0:
		for i in _tokens.size():
			if not _available[i]:
				continue
			var center := tray_center(i)
			var hit := point.distance_to(center) <= 29
			if _compact(i):
				hit = Rect2(center - Vector2(29, 16), COMPACT_CELL).has_point(point)
			if hit:
				_selected = i
				_pointer = id
				_grab_offset = center - point
				_last_point = point
				_last_time = Time.get_ticks_msec()
				_velocity = Vector2.ZERO
				_tokens[i].z_index = 3
				_shadow.z_index = 2
				_shadow.show()
				handling_changed.emit(true)
				break
	if id != _pointer:
		return
	get_viewport().set_input_as_handled()
	# 使用逻辑点而非物理像素，窗口放大不改变甩动距离。停住再放手不带惯性。
	var now := Time.get_ticks_msec()
	var elapsed := (now - _last_time) * 0.001
	if elapsed > 0.09:
		_velocity = Vector2.ZERO
	if point != _last_point:
		var instant := (point - _last_point) / maxf(elapsed, 0.008)
		_velocity = _velocity.lerp(instant, 0.68)
		_last_time = now
		_last_point = point
	var center := point + _grab_offset
	_pose(center, 12, clampf(_velocity.x / 3800, -0.35, 0.35))
	if up or canceled:
		_release(center, canceled)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _pointer != RELEASED:
		_release(_last_point + _grab_offset, true)


func _release(start: Vector2, canceled: bool) -> void:
	_pointer = RELEASED
	var speed := minf(_velocity.length(), 2200.0)
	var drift := _velocity.limit_length(2200) * 0.16
	var end := start + drift
	# 拖到牌桌后松手可直接落桌；只有在桌外松手的短甩才要求向上且预计落点在桌内。
	var hit := target.has_point(start)
	if hit:
		var inset := target.grow(-12)
		end = (start + drift.limit_length(46.0)).clamp(inset.position, inset.end)
	else:
		hit = _velocity.y < -320 and target.has_point(end) and start.y < tray_center(_selected).y - 15
	released.emit(hit and not canceled)
	var tween := create_tween()
	if not hit or canceled:
		var peak := start + drift.limit_length(34.0)
		tween.tween_method(_pose.bind(8.0, 0.1), start, peak, 0.08)
		tween.tween_method(_pose.bind(0.0, 0.0), peak, tray_center(_selected), 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		var spin := (TAU + speed * 0.002) * (-1 if _velocity.x < 0 else 1)
		var height := 32.0 + speed * 0.024
		tween.tween_method(func(t: float):
			_pose(start.lerp(end, t), 12 * (1 - t) + height * sin(PI * t), spin * t)
		, 0.0, 1.0, 0.38 + speed * 0.00004)
		tween.tween_callback(_sound.play)
		tween.tween_method(func(t: float):
			_pose(end, 15 * sin(PI * t), spin + 0.35 * t)
			_tokens[_selected].scale *= Vector2(1.0 + 0.08 * cos(PI * t), 1.0 - 0.12 * cos(PI * t))
		, 0.0, 1.0, 0.17)
		tween.tween_property(_tokens[_selected], "scale", Vector2.ONE, 0.08).set_trans(Tween.TRANS_BACK)
	tween.tween_callback(_finish.bind(hit and not canceled))


func _pose(center: Vector2, height: float, angle: float) -> void:
	var token := _tokens[_selected]
	token.position = center - HALF - Vector2(0, height)
	token.rotation = angle
	token.scale = Vector2.ONE * (1.0 + height / 230.0)
	_shadow.position = center - _shadow.pivot_offset + Vector2(height * 0.15, 4)
	_shadow.scale = Vector2(1.0, 0.78) * (1.0 + height / 150.0)
	_shadow.modulate.a = 0.55 - height * 0.003


func _finish(hit: bool) -> void:
	var index := _selected
	var center := _tokens[index].position + HALF
	var angle := _tokens[index].rotation
	_shadow.hide()
	_tokens[index].z_index = 0
	_pose(tray_center(index), 0, 0)
	if _compact(index):
		_tokens[index].scale = Vector2.ONE * COMPACT_SCALE
	_selected = -1
	if hit:
		landed.emit(index, center, angle)
	handling_changed.emit(false)
