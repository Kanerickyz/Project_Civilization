class_name FlatBoardView
extends Control
## 皇室战争式纯 2D 俯视战场。部署参考格保留；自动战单位按连续坐标绘制。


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
	var in_battle := state.phase == MatchState.Phase.BATTLE
	var line_a := 0.22 if in_battle else 0.55
	for y in MatchState.ROWS:
		for x in MatchState.COLS:
			var cell := Vector2i(x, y)
			var rect := _cell_rect(cell)
			var fill := Color(0.18, 0.28, 0.22, 1.0)
			if state.is_player_half(cell):
				fill = Color(0.20, 0.32, 0.42, 1.0)
			else:
				fill = Color(0.34, 0.22, 0.22, 1.0)
			if in_battle:
				fill = fill.lerp(Color(0.12, 0.14, 0.15, 1.0), 0.25)
			draw_rect(rect, fill)
			draw_rect(rect, Color(0.05, 0.07, 0.08, line_a), false, 2.0)
	# midline
	var mid_y := _cell_rect(Vector2i(0, MatchState.PLAYER_MAX_ROW)).position.y - CELL_GAP * 0.5
	draw_line(
		Vector2(_origin.x, mid_y),
		Vector2(_origin.x + MatchState.COLS * (_cell_size + CELL_GAP) - CELL_GAP, mid_y),
		Color(0.96, 0.78, 0.16, 0.65 if in_battle else 0.95),
		3.0
	)
	for entity in state.entities:
		if not entity.alive:
			continue
		_draw_entity(entity)


func _draw_entity(entity: BoardEntity) -> void:
	var center := _world_to_screen(entity.pos)
	var body_size := _cell_size * (0.72 if entity.def.is_building else 0.62)
	var rect := Rect2(center - Vector2(body_size, body_size) * 0.5, Vector2(body_size, body_size))
	var rim := Color(0.28, 0.48, 0.78, 0.98)
	if entity.faction == MatchState.Faction.ENEMY:
		rim = Color(0.86, 0.28, 0.26, 0.98)
	# Thick outline plate for icon readability (Supercell-style).
	draw_rect(rect.grow(2.0), Color(0.06, 0.07, 0.09, 0.92))
	draw_rect(rect, Color(0.10, 0.12, 0.14, 0.72))
	draw_rect(rect, rim, false, 3.0)

	var icon := _texture_for(entity.def)
	var font: Font = _board_font()
	var fs := int(maxi(10, int(_cell_size * 0.20)))
	if icon != null:
		var icon_size := body_size * 0.72
		var icon_rect := Rect2(
			center - Vector2(icon_size, icon_size) * 0.5 - Vector2(0, 2),
			Vector2(icon_size, icon_size)
		)
		draw_texture_rect(icon, icon_rect, false)
	else:
		var label := entity.def.short_label
		var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(
			font,
			center - Vector2(text_size.x * 0.5, 2.0),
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
		center + Vector2(-hp_size.x * 0.5, body_size * 0.42),
		hp_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		fs,
		Color(1, 0.95, 0.75, 0.95)
	)


func _world_to_screen(world: Vector2) -> Vector2:
	# world y up from bottom in logic; screen y grows downward
	var draw_y := float(MatchState.ROWS) - world.y
	return _origin + Vector2(
		world.x * (_cell_size + CELL_GAP) - CELL_GAP * 0.5,
		draw_y * (_cell_size + CELL_GAP) - CELL_GAP * 0.5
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
	var draw_row := (MatchState.ROWS - 1) - cell.y
	var pos := _origin + Vector2(
		cell.x * (_cell_size + CELL_GAP),
		draw_row * (_cell_size + CELL_GAP)
	)
	return Rect2(pos, Vector2(_cell_size, _cell_size))


func _board_font() -> Font:
	var font := UiTheme.load_font()
	if font != null:
		return font
	return ThemeDB.fallback_font


func cell_at_local(local_pos: Vector2) -> Vector2i:
	_recompute_layout()
	for y in MatchState.ROWS:
		for x in MatchState.COLS:
			var cell := Vector2i(x, y)
			if _cell_rect(cell).has_point(local_pos):
				return cell
	return Vector2i(-1, -1)


func _cell_at(local_pos: Vector2) -> Vector2i:
	return cell_at_local(local_pos)
