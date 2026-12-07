class_name PveFlatBoardView
extends Control
## 皇室战争式竖屏俯视平面战场：正交方格、己方在下、敌方在上。无斜 45°/伪 3D。

signal cell_clicked(cell: Vector2i)

const TacticalFactionScript := preload("res://scripts/units/tactical_faction.gd")
const UI_FONT := preload("res://resources/ui/ui_font.tres")

const COLOR_ENEMY_A := Color("3a2a28")
const COLOR_ENEMY_B := Color("2e2220")
const COLOR_PLAYER_A := Color("243a2e")
const COLOR_PLAYER_B := Color("1c3026")
const COLOR_LINE := Color(1, 1, 1, 0.08)
const COLOR_DEPLOY := Color(0.35, 0.85, 0.55, 0.35)
const COLOR_RIVER := Color("1a3a55")

var grid_width: int = 6
var grid_height: int = 10
var _units: Array = []
var _deploy_cells: Dictionary = {} # Vector2i -> true
var _cell_px: float = 48.0
var _origin: Vector2 = Vector2.ZERO
var _sprites: Dictionary = {} # TacticalUnitInstance -> Sprite2D
var _hp_labels: Dictionary = {} # TacticalUnitInstance -> Label
var _field: Control
var _units_root: Control


func setup(width: int, height: int) -> void:
	grid_width = width
	grid_height = height
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	if _field == null:
		_field = Control.new()
		_field.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_field)
		_units_root = Control.new()
		_units_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_field.add_child(_units_root)
	_layout_field()
	queue_redraw()


func set_deploy_cells(cells: Array) -> void:
	_deploy_cells.clear()
	for c in cells:
		if c is Vector2i:
			_deploy_cells[c] = true
	queue_redraw()


func sync_units(units: Array) -> void:
	_units = units
	var alive: Dictionary = {}
	for u in units:
		if u == null or not u.is_alive():
			continue
		alive[u] = true
		_ensure_sprite(u)
		_place_sprite(u)
	var stale: Array = []
	for key in _sprites.keys():
		if not alive.has(key):
			stale.append(key)
	for key in stale:
		_remove_sprite(key)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout_field()
		sync_units(_units)


func _layout_field() -> void:
	if grid_width <= 0 or grid_height <= 0:
		return
	var pad_x := 12.0
	var pad_top := 96.0
	var pad_bottom := 118.0
	var avail_w := maxf(1.0, size.x - pad_x * 2.0)
	var avail_h := maxf(1.0, size.y - pad_top - pad_bottom)
	_cell_px = minf(avail_w / float(grid_width), avail_h / float(grid_height))
	var board_w := _cell_px * float(grid_width)
	var board_h := _cell_px * float(grid_height)
	_origin = Vector2((size.x - board_w) * 0.5, pad_top + (avail_h - board_h) * 0.5)
	if _field != null:
		_field.position = _origin
		_field.size = Vector2(board_w, board_h)


func _draw() -> void:
	if grid_width <= 0:
		return
	var mid_y := int(grid_height / 2)
	for y in range(grid_height):
		for x in range(grid_width):
			var cell := Vector2i(x, y)
			var rect := _cell_rect(cell)
			var base: Color
			if y < mid_y:
				base = COLOR_ENEMY_A if (x + y) % 2 == 0 else COLOR_ENEMY_B
			else:
				base = COLOR_PLAYER_A if (x + y) % 2 == 0 else COLOR_PLAYER_B
			draw_rect(rect, base)
			if _deploy_cells.has(cell):
				draw_rect(rect, COLOR_DEPLOY)
			draw_rect(rect, COLOR_LINE, false, 1.0)
	# 中线「河」：皇室战争式上下半场分割感。
	var river := Rect2(
		_origin.x,
		_origin.y + float(mid_y) * _cell_px - _cell_px * 0.08,
		_cell_px * float(grid_width),
		_cell_px * 0.16
	)
	draw_rect(river, COLOR_RIVER)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var cell := _cell_at(mb.position)
			if cell.x >= 0:
				cell_clicked.emit(cell)
				accept_event()


func _cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(
		_origin + Vector2(float(cell.x) * _cell_px, float(cell.y) * _cell_px),
		Vector2(_cell_px, _cell_px)
	)


func _cell_at(local_pos: Vector2) -> Vector2i:
	var p := local_pos - _origin
	if p.x < 0.0 or p.y < 0.0:
		return Vector2i(-1, -1)
	var gx := int(p.x / _cell_px)
	var gy := int(p.y / _cell_px)
	if gx < 0 or gy < 0 or gx >= grid_width or gy >= grid_height:
		return Vector2i(-1, -1)
	return Vector2i(gx, gy)


func _ensure_sprite(unit: TacticalUnitInstance) -> void:
	if _sprites.has(unit):
		return
	var spr := Sprite2D.new()
	spr.centered = true
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_units_root.add_child(spr)
	_sprites[unit] = spr
	var hp := Label.new()
	hp.add_theme_font_override("font", UI_FONT)
	hp.add_theme_font_size_override("font_size", 11)
	hp.add_theme_color_override("font_color", Color("e8f0f6"))
	hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_units_root.add_child(hp)
	_hp_labels[unit] = hp


func _place_sprite(unit: TacticalUnitInstance) -> void:
	var spr: Sprite2D = _sprites[unit]
	var tex: Texture2D = null
	if unit.def != null:
		if unit.faction == TacticalFactionScript.Id.PLAYER:
			tex = unit.def.texture_blue
		else:
			tex = unit.def.texture_red
		if tex == null:
			tex = unit.def.texture_blue if unit.def.texture_blue != null else unit.def.texture_red
	spr.texture = tex
	var scale_mul := 0.85
	if unit.def != null:
		scale_mul = unit.def.visual_scale if unit.def.visual_scale > 0.0 else 0.85
	if tex != null:
		var target := _cell_px * 0.78 * scale_mul
		var th := float(tex.get_height())
		if th > 0.0:
			spr.scale = Vector2.ONE * (target / th)
	# 精灵在 _units_root 内，原点即棋盘左上。
	var center := Vector2(
		(float(unit.cell.x) + 0.5) * _cell_px,
		(float(unit.cell.y) + 0.5) * _cell_px
	)
	spr.position = center
	var hp: Label = _hp_labels[unit]
	hp.text = "%d" % unit.hp
	hp.size = Vector2(_cell_px, 16.0)
	hp.position = Vector2(float(unit.cell.x) * _cell_px, float(unit.cell.y) * _cell_px - 2.0)


func _remove_sprite(unit: Variant) -> void:
	if _sprites.has(unit):
		var spr: Sprite2D = _sprites[unit]
		_sprites.erase(unit)
		if is_instance_valid(spr):
			spr.queue_free()
	if _hp_labels.has(unit):
		var hp: Label = _hp_labels[unit]
		_hp_labels.erase(unit)
		if is_instance_valid(hp):
			hp.queue_free()
