class_name FlatBoardView
extends Control
## 皇室战争式纯 2D 俯视方格盘（非斜 45°）。己方在下、敌方在上。


signal cell_pressed(cell: Vector2i)

const CELL_GAP := 2.0

var state: MatchState
var _cell_size: float = 56.0
var _origin: Vector2 = Vector2.ZERO
var _icon_cache: Dictionary = {} # String path -> Texture2D


func set_match_state(p_state: MatchState) -> void:
	state = p_state
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_recompute_layout()
		queue_redraw()


func _recompute_layout() -> void:
	if state == null:
		return
	var cols := float(MatchState.COLS)
	var rows := float(MatchState.ROWS)
	var avail_w := size.x - 8.0
	var avail_h := size.y - 8.0
	_cell_size = minf(avail_w / cols, avail_h / rows) - CELL_GAP
	var board_w := cols * (_cell_size + CELL_GAP) - CELL_GAP
	var board_h := rows * (_cell_size + CELL_GAP) - CELL_GAP
	_origin = Vector2((size.x - board_w) * 0.5, (size.y - board_h) * 0.5)


func _draw() -> void:
	if state == null:
		return
	_recompute_layout()
	for y in MatchState.ROWS:
		for x in MatchState.COLS:
			var cell := Vector2i(x, y)
			var rect := _cell_rect(cell)
			var fill := Color(0.18, 0.28, 0.22, 1.0)
			if state.is_player_half(cell):
				fill = Color(0.20, 0.32, 0.42, 1.0)
			else:
				fill = Color(0.34, 0.22, 0.22, 1.0)
			draw_rect(rect, fill)
			draw_rect(rect, Color(0.05, 0.07, 0.08, 0.85), false, 1.0)
	# midline
	var mid_y := _cell_rect(Vector2i(0, MatchState.PLAYER_MAX_ROW)).position.y - CELL_GAP * 0.5
	draw_line(
		Vector2(_origin.x, mid_y),
		Vector2(_origin.x + MatchState.COLS * (_cell_size + CELL_GAP) - CELL_GAP, mid_y),
		Color(0.92, 0.86, 0.55, 0.9),
		2.0
	)
	for entity in state.entities:
		if not entity.alive:
			continue
		_draw_entity(entity)


func _draw_entity(entity: BoardEntity) -> void:
	var rect := _cell_rect(entity.cell).grow(-3.0)
	var rim := Color(0.25, 0.48, 0.85, 0.95)
	if entity.faction == MatchState.Faction.ENEMY:
		rim = Color(0.85, 0.28, 0.26, 0.95)
	draw_rect(rect, Color(0.08, 0.09, 0.11, 0.72))
	draw_rect(rect, rim, false, 2.0)

	var icon := _texture_for(entity.def)
	var font: Font = _board_font()
	var fs := int(maxi(10, int(_cell_size * 0.22)))
	if icon != null:
		var icon_size := minf(rect.size.x, rect.size.y) * 0.62
		var icon_rect := Rect2(
			rect.position + Vector2((rect.size.x - icon_size) * 0.5, 2.0),
			Vector2(icon_size, icon_size)
		)
		draw_texture_rect(icon, icon_rect, false)
	else:
		var label := entity.def.short_label
		var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(
			font,
			rect.position + Vector2((rect.size.x - text_size.x) * 0.5, rect.size.y * 0.42),
			label,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			fs,
			Color(1, 1, 1, 0.95)
		)

	var hp_text := "%d" % entity.hp
	var hp_size := font.get_string_size(hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	draw_string(
		font,
		rect.position + Vector2((rect.size.x - hp_size.x) * 0.5, rect.size.y - 4.0),
		hp_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		fs,
		Color(1, 0.95, 0.75, 0.95)
	)


func _texture_for(def: EntityDef) -> Texture2D:
	var path := def.icon_path
	if path.is_empty():
		path = IconCatalog.path_for_kind(def.kind)
	if path.is_empty():
		return null
	if _icon_cache.has(path):
		return _icon_cache[path] as Texture2D
	var tex := IconCatalog.texture(path)
	_icon_cache[path] = tex
	return tex


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var cell := _cell_at(mb.position)
			if cell.x >= 0:
				cell_pressed.emit(cell)


func _cell_rect(cell: Vector2i) -> Rect2:
	# row 0 at bottom (player), high y toward top of screen
	var draw_row := (MatchState.ROWS - 1) - cell.y
	var pos := _origin + Vector2(
		cell.x * (_cell_size + CELL_GAP),
		draw_row * (_cell_size + CELL_GAP)
	)
	return Rect2(pos, Vector2(_cell_size, _cell_size))


func _board_font() -> Font:
	var font := load("res://resources/ui/ui_font.tres") as Font
	if font != null:
		return font
	font = load("res://assets/fonts/DroidSansFallbackFull.ttf") as Font
	if font != null:
		return font
	return ThemeDB.fallback_font


func _cell_at(local_pos: Vector2) -> Vector2i:
	_recompute_layout()
	for y in MatchState.ROWS:
		for x in MatchState.COLS:
			var cell := Vector2i(x, y)
			if _cell_rect(cell).has_point(local_pos):
				return cell
	return Vector2i(-1, -1)
