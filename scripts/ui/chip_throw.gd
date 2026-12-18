class_name ChipThrow
extends Control
## 仅负责拿取、投掷与落点。只有真实落桌且命中时，才通知对局尝试扣除。

signal handling_changed(busy: bool)
signal released(on_target: bool)
signal landed(index: int)

const GOLD := preload("res://assets/poker/gold.png")
const TRAY := preload("res://assets/poker/tray.png")
const CLINK := preload("res://assets/poker/clink.wav")
const TRAY_POS := Vector2(16, 733)
const HALF := Vector2(34, 34)
const MOUSE := -1
const RELEASED := -2

var enabled := false
var target: Rect2
var _tokens: Array[TextureRect] = []
var _shadow: Panel
var _sound: AudioStreamPlayer
var _caption: Label
var _selected := -1
var _pointer := RELEASED
var _grab_offset: Vector2
var _last_point: Vector2
var _last_time: int
var _velocity: Vector2


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	UiTheme.picture(self, TRAY, Rect2(TRAY_POS, Vector2(361, 89)))
	UiTheme.caption(self, ChipRack.TITLES[ChipRack.Kind.GOLD], Rect2(27, 744, 98, 28), 18, UiTheme.GOLD)
	_caption = UiTheme.caption(self, "", Rect2(27, 779, 98, 23), 13)
	_shadow = UiTheme.panel(self, Rect2(0, 0, 60, 60), Color.BLACK, Color.BLACK)
	_shadow.add_theme_stylebox_override("panel", UiTheme.frame(Color.BLACK, Color.BLACK, 30))
	_shadow.pivot_offset = Vector2(30, 30)
	_shadow.hide()
	for i in ChipRack.CAPACITY:
		_tokens.append(UiTheme.picture(self, GOLD, Rect2(_home(i) - HALF, HALF * 2)))
	_sound = AudioStreamPlayer.new()
	_sound.stream = CLINK
	_sound.volume_db = -5.0
	add_child(_sound)


func refresh(rack: ChipRack) -> void:
	for i in _tokens.size():
		_tokens[i].visible = rack.kind_at(i) == ChipRack.Kind.GOLD
	_caption.text = "三关共用" if rack.remaining(ChipRack.Effect.REDEAL_ROUND) else "已用完"


func _home(index: int) -> Vector2:
	return TRAY_POS + Vector2(149 + 79 * index, 42)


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
			if _tokens[i].visible and point.distance_to(_home(i)) <= 36:
				_selected = i
				_pointer = id
				_grab_offset = _home(i) - point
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
		hit = _velocity.y < -320 and target.has_point(end) and start.y < _home(_selected).y - 15
	released.emit(hit and not canceled)
	var tween := create_tween()
	if not hit or canceled:
		var peak := start + drift.limit_length(34.0)
		tween.tween_method(_pose.bind(8.0, 0.1), start, peak, 0.08)
		tween.tween_method(_pose.bind(0.0, 0.0), peak, _home(_selected), 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		var spin := (TAU + speed * 0.002) * (-1 if _velocity.x < 0 else 1)
		var height := 32.0 + speed * 0.024
		tween.tween_method(func(t: float):
			_pose(start.lerp(end, t), 12 * (1 - t) + height * sin(PI * t), spin * t)
		, 0.0, 1.0, 0.38 + speed * 0.00004)
		tween.tween_callback(_sound.play)
		tween.tween_method(func(t: float):
			_pose(end, 13 * sin(PI * t), spin + 0.35 * t)
		, 0.0, 1.0, 0.17)
		tween.tween_interval(0.10)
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
	_shadow.hide()
	_tokens[index].z_index = 0
	_selected = -1
	if hit:
		landed.emit(index)
	handling_changed.emit(false)
