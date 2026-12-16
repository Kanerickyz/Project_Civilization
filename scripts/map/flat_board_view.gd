class_name FlatBoardView
extends Control
## 皇室战争式纯 2D 俯视战场。部署参考格保留；自动战单位按连续坐标绘制。
## 打击感：CanvasItem 绘制震屏偏移 / 受击白闪 / 投掷物（无 Light2D）。


signal cell_pressed(cell: Vector2i)

const CELL_GAP := 2.0

var state: MatchState
var juice: CombatHitJuice = CombatHitJuice.new()
var _cell_size: float = 56.0
var _origin: Vector2 = Vector2.ZERO
var _icon_cache: Dictionary = {} # String path -> Texture2D
var _flash_shader: Shader = null
var _flash_material: ShaderMaterial = null


func _ready() -> void:
	set_process(false)
	_ensure_flash_material()


func set_match_state(p_state: MatchState) -> void:
	state = p_state
	if state == null or state.phase != MatchState.Phase.BATTLE:
		juice.clear()
		set_process(false)
	queue_redraw()


func ingest_combat_hits(hits: Array) -> void:
	if hits.is_empty():
		return
	juice.ingest_hits(hits)
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	juice.tick(delta)
	queue_redraw()
	if not juice.has_active():
		set_process(false)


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
	var shake := juice.shake_offset()
	draw_set_transform(shake, 0.0, Vector2.ONE)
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
	_draw_projectiles()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_entity(entity: BoardEntity) -> void:
	var center := _world_to_screen(entity.pos)
	var body_size := _cell_size * (0.72 if entity.def.is_building else 0.62)
	var rect := Rect2(center - Vector2(body_size, body_size) * 0.5, Vector2(body_size, body_size))
	var rim := Color(0.28, 0.48, 0.78, 0.98)
	if entity.faction == MatchState.Faction.ENEMY:
		rim = Color(0.86, 0.28, 0.26, 0.98)
	var flash := juice.flash_strength(entity.id)
	# Thick outline plate for icon readability (Supercell-style).
	draw_rect(rect.grow(2.0), Color(0.06, 0.07, 0.09, 0.92))
	draw_rect(rect, Color(0.10, 0.12, 0.14, 0.72))
	draw_rect(rect, rim, false, 3.0)

	var icon := _texture_for(entity.def)
	var font: Font = _board_font()
	var fs := int(maxi(10, int(_cell_size * 0.20)))
	var icon_modulate := Color(1, 1, 1, 1)
	if flash > 0.0:
		## 高亮趋向纯白（与 hit_flash.gdshader 同语义）。
		icon_modulate = Color(1, 1, 1, 1).lerp(Color(2.2, 2.2, 2.2, 1), flash)
		if _flash_material != null:
			_flash_material.set_shader_parameter("flash", flash)
	if icon != null:
		var icon_size := body_size * 0.72
		var icon_rect := Rect2(
			center - Vector2(icon_size, icon_size) * 0.5 - Vector2(0, 2),
			Vector2(icon_size, icon_size)
		)
		draw_texture_rect(icon, icon_rect, false, icon_modulate)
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
			Color(1, 1, 1, 0.95).lerp(Color(1, 1, 1, 1), flash)
		)

	if flash > 0.05:
		## CanvasItem 白闪罩层：峰值接近全白剪影。
		var cover := Color(1, 1, 1, 0.22 + flash * 0.72)
		draw_rect(rect.grow(1.0), cover)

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


func _draw_projectiles() -> void:
	for p in juice.projectiles:
		var from: Vector2 = p["from"]
		var to: Vector2 = p["to"]
		var age: float = float(p["age"])
		var duration: float = maxf(float(p["duration"]), 0.001)
		var t := clampf(age / duration, 0.0, 1.0)
		## 轻微弧线，俯视可读。
		var mid := from.lerp(to, 0.5) + Vector2(0, 0.35)
		var a := from.lerp(mid, t)
		var b := mid.lerp(to, t)
		var pos := a.lerp(b, t)
		var screen := _world_to_screen(pos)
		var tip := _world_to_screen(pos.lerp(to, 0.12))
		var dir := tip - screen
		if dir.length_squared() < 0.01:
			dir = _world_to_screen(to) - _world_to_screen(from)
		if dir.length_squared() < 0.01:
			continue
		dir = dir.normalized()
		var perp := Vector2(-dir.y, dir.x)
		var len := _cell_size * (0.28 if str(p.get("kind", "arrow")) == "arrow" else 0.22)
		var half := _cell_size * 0.055
		var p0 := screen + dir * len * 0.55
		var p1 := screen - dir * len * 0.45 + perp * half
		var p2 := screen - dir * len * 0.45 - perp * half
		var fill := Color(0.98, 0.92, 0.55, 0.95)
		var kind := str(p.get("kind", ""))
		if kind == "bolt":
			fill = Color(0.85, 0.95, 1.0, 0.95)
		elif kind == "stone":
			fill = Color(0.72, 0.62, 0.48, 0.95)
		elif kind == "rocket":
			fill = Color(1.0, 0.55, 0.28, 0.95)
		draw_colored_polygon(PackedVector2Array([p0, p1, p2]), fill)
		draw_line(screen - dir * len * 0.2, p0, Color(0.15, 0.12, 0.08, 0.85), 1.5)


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


func _ensure_flash_material() -> void:
	if _flash_material != null:
		return
	_flash_shader = load("res://assets/shaders/hit_flash.gdshader") as Shader
	if _flash_shader == null:
		return
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = _flash_shader
	## 材质可供后续 Sprite2D 覆盖层复用；当前主路径用 CanvasItem 绘制白闪以兼容 _draw。
	_flash_material.set_shader_parameter("flash", 0.0)
