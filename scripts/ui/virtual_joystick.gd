extends Control
## 竖屏左下虚拟摇杆（土豆兄弟式）：拖动输出归一化方向；松手归零。


signal direction_changed(dir: Vector2)

const BASE_RADIUS := 56.0
const KNOB_RADIUS := 22.0
const DEADZONE := 0.12

var _active: bool = false
var _pointer: int = -1
var _knob_offset: Vector2 = Vector2.ZERO
var _dir: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(BASE_RADIUS * 2.0 + 16.0, BASE_RADIUS * 2.0 + 16.0)
	size = custom_minimum_size


func get_direction() -> Vector2:
	return _dir


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and not _active:
			_active = true
			_pointer = touch.index
			_update_from_local(touch.position)
			accept_event()
		elif not touch.pressed and _active and touch.index == _pointer:
			_reset()
			accept_event()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _active and drag.index == _pointer:
			_update_from_local(drag.position)
			accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed and not _active:
			_active = true
			_pointer = -1
			_update_from_local(mb.position)
			accept_event()
		elif not mb.pressed and _active and _pointer < 0:
			_reset()
			accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _active and _pointer < 0 and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_update_from_local(mm.position)
			accept_event()


func _update_from_local(local: Vector2) -> void:
	var center := size * 0.5
	var delta := local - center
	var max_len := BASE_RADIUS - KNOB_RADIUS * 0.35
	if delta.length() > max_len:
		delta = delta.normalized() * max_len
	_knob_offset = delta
	var raw := delta / max_len
	if raw.length() < DEADZONE:
		raw = Vector2.ZERO
	elif raw.length() > 1.0:
		raw = raw.normalized()
	## 屏幕 Y 向下为正；世界 Y 向上朝敌，故取反。
	raw = Vector2(raw.x, -raw.y)
	if not raw.is_equal_approx(_dir):
		_dir = raw
		direction_changed.emit(_dir)
	queue_redraw()


func _reset() -> void:
	_active = false
	_pointer = -1
	_knob_offset = Vector2.ZERO
	if not _dir.is_equal_approx(Vector2.ZERO):
		_dir = Vector2.ZERO
		direction_changed.emit(_dir)
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, BASE_RADIUS, Color(0.10, 0.16, 0.24, 0.72))
	draw_arc(center, BASE_RADIUS, 0.0, TAU, 48, Color(0.06, 0.07, 0.09, 0.95), 3.0, true)
	draw_circle(center + _knob_offset, KNOB_RADIUS, Color(0.96, 0.78, 0.16, 0.92))
	draw_arc(
		center + _knob_offset,
		KNOB_RADIUS,
		0.0,
		TAU,
		32,
		Color(0.06, 0.07, 0.09, 0.95),
		2.5,
		true
	)
