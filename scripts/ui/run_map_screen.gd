extends Control
## 远征节点图：选路、经营节点结算、进入战斗节点。


@onready var _title_label: Label = %TitleLabel
@onready var _status_label: Label = %StatusLabel
@onready var _resource_label: Label = %ResourceLabel
@onready var _graph_box: Control = %GraphBox
@onready var _economy_panel: VBoxContainer = %EconomyPanel
@onready var _economy_hint: Label = %EconomyHint
@onready var _economy_drop: Panel = %EconomyDropZone
@onready var _btn_supply: Button = %SupplyButton
@onready var _btn_age: Button = %AgeUpButton
@onready var _btn_restart: Button = %RestartButton
@onready var _btn_menu: Button = %MenuButton
@onready var _background: ColorRect = $Background

var _node_buttons: Dictionary = {} # id -> Button
var _economy_node_id: int = -1
var _drag_action: String = "" # "supply" | "age"
var _drag_active: bool = false
var _ghost: Label = null


func _ready() -> void:
	UiTheme.apply(self)
	UiTheme.style_background(_background)
	UiTheme.style_label(_title_label)
	UiTheme.style_label(_resource_label, true)
	UiTheme.style_label(_status_label, true)
	UiTheme.style_label(_economy_hint, true)
	UiTheme.style_panel(_economy_drop)
	var drop_hint := _economy_drop.get_node_or_null("DropHint") as Label
	if drop_hint != null:
		UiTheme.style_label(drop_hint, true)
	UiTheme.style_button(_btn_supply, UiTheme.Role.PRIMARY, 48.0)
	UiTheme.style_button(_btn_age, UiTheme.Role.SECONDARY, 48.0)
	UiTheme.style_button(_btn_restart, UiTheme.Role.PRIMARY, 48.0)
	UiTheme.style_button(_btn_menu, UiTheme.Role.DANGER, 48.0)
	if not RunSession.has_active_run():
		RunSession.begin_run()
	_btn_supply.pressed.connect(_on_supply_pressed)
	_btn_age.pressed.connect(_on_age_pressed)
	_btn_restart.pressed.connect(_on_restart_pressed)
	_btn_menu.pressed.connect(_on_menu_pressed)
	_btn_supply.button_down.connect(_begin_economy_drag.bind("supply"))
	_btn_age.button_down.connect(_begin_economy_drag.bind("age"))
	_economy_panel.visible = false
	_rebuild_graph()
	_refresh()


func _graph_layout() -> Dictionary:
	var run := RunSession.active
	var max_c := 5
	var max_r := 2
	if run != null and run.graph != null:
		max_c = maxi(run.graph.max_col(), 1)
		max_r = maxi(run.graph.max_row(), 1)
	var box_w := maxf(_graph_box.size.x, 360.0)
	var box_h := maxf(_graph_box.size.y, 300.0)
	var btn_w := 62.0 if max_c >= 5 else 70.0
	var btn_h := 50.0 if max_r >= 2 else 56.0
	var origin := Vector2(12, 20)
	var col_w := (box_w - origin.x * 2.0 - btn_w) / float(max_c)
	var row_h := (box_h - origin.y * 2.0 - btn_h) / float(maxi(max_r, 1))
	col_w = clampf(col_w, 54.0, 78.0)
	row_h = clampf(row_h, 56.0, 72.0)
	return {
		"origin": origin,
		"col_w": col_w,
		"row_h": row_h,
		"btn_w": btn_w,
		"btn_h": btn_h,
	}


func _rebuild_graph() -> void:
	for child in _graph_box.get_children():
		child.queue_free()
	_node_buttons.clear()
	var run := RunSession.active
	if run == null:
		return
	var layout := _graph_layout()
	var origin: Vector2 = layout["origin"]
	var col_w: float = layout["col_w"]
	var row_h: float = layout["row_h"]
	var btn_w: float = layout["btn_w"]
	var btn_h: float = layout["btn_h"]
	var edge_layer := Control.new()
	edge_layer.name = "Edges"
	edge_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	edge_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_graph_box.add_child(edge_layer)
	edge_layer.draw.connect(_draw_edges.bind(edge_layer))
	for node in run.graph.nodes:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(btn_w, btn_h)
		btn.position = origin + Vector2(float(node.col) * col_w, float(node.row) * row_h)
		btn.text = "%s\n%s" % [node.type_label(), node.title]
		btn.clip_text = true
		btn.add_theme_font_size_override("font_size", 11)
		UiTheme.apply_to_node(btn)
		UiTheme.style_button(btn, UiTheme.Role.TERTIARY, btn_h)
		btn.pressed.connect(_on_node_pressed.bind(node.id))
		_graph_box.add_child(btn)
		_node_buttons[node.id] = btn
	edge_layer.queue_redraw()


func _draw_edges(canvas: Control) -> void:
	var run := RunSession.active
	if run == null:
		return
	var layout := _graph_layout()
	var origin: Vector2 = layout["origin"]
	var col_w: float = layout["col_w"]
	var row_h: float = layout["row_h"]
	var half := Vector2(float(layout["btn_w"]) * 0.5, float(layout["btn_h"]) * 0.5)
	for node in run.graph.nodes:
		var from_pos := origin + Vector2(float(node.col) * col_w, float(node.row) * row_h) + half
		for to_id in node.edges:
			var to_node := run.graph.get_node(to_id)
			if to_node == null:
				continue
			var to_pos := origin + Vector2(float(to_node.col) * col_w, float(to_node.row) * row_h) + half
			canvas.draw_line(from_pos, to_pos, Color(0.92, 0.86, 0.55, 0.85), 3.0)


func _refresh() -> void:
	var run := RunSession.active
	if run == null:
		return
	_title_label.text = "%s远征" % RunState.CIVILIZATION_NAME
	_resource_label.text = "金 %d · 木 %d · %s · 种子 %d" % [
		run.gold, run.wood, run.age_label(), run.seed_value
	]
	if run.outcome == RunState.Outcome.WON:
		_status_label.text = run.status_text if not run.status_text.is_empty() else "远征胜利"
		_economy_panel.visible = false
	elif run.outcome == RunState.Outcome.LOST:
		_status_label.text = run.status_text if not run.status_text.is_empty() else "远征失败"
		_economy_panel.visible = false
	elif _economy_node_id >= 0:
		_status_label.text = "经营节点：拖入投放区或点按领取"
	else:
		_status_label.text = "选择相邻节点推进"
	for id in _node_buttons.keys():
		var btn: Button = _node_buttons[id]
		var node := run.graph.get_node(int(id))
		var done := run.is_completed(int(id))
		var reach := run.is_reachable(int(id))
		btn.disabled = run.outcome != RunState.Outcome.ONGOING or (not reach and not done)
		if done:
			btn.modulate = Color(0.75, 1.0, 0.78, 1)
		elif reach:
			btn.modulate = Color(1.0, 0.98, 0.82, 1)
		else:
			btn.modulate = Color(0.72, 0.74, 0.78, 1)
		if node != null and node.id == run.graph.final_id:
			btn.add_theme_font_size_override("font_size", 12)
	_btn_restart.visible = run.outcome != RunState.Outcome.ONGOING
	if _economy_panel.visible:
		_btn_age.disabled = not run.can_age_up()
		_economy_hint.text = "补给 +%d金 +%d木；升时代 金%d 木%d（可拖入投放区）" % [
			RunState.SUPPLY_GOLD, RunState.SUPPLY_WOOD, RunState.AGE_UP_GOLD, RunState.AGE_UP_WOOD
		]


func _begin_economy_drag(action: String) -> void:
	if not _economy_panel.visible or _economy_node_id < 0:
		return
	if action == "age":
		var run := RunSession.active
		if run == null or not run.can_age_up():
			return
	_drag_action = action
	_drag_active = true
	_ensure_ghost("拖入投放区" if action == "supply" else "拖入升时代")


func _ensure_ghost(text: String) -> void:
	if _ghost == null:
		_ghost = Label.new()
		_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ghost.z_index = 40
		add_child(_ghost)
		UiTheme.style_label(_ghost)
		_ghost.add_theme_font_size_override("font_size", 14)
	_ghost.text = text
	_ghost.visible = true
	_ghost.global_position = get_global_mouse_position() + Vector2(12, -28)


func _clear_drag() -> void:
	_drag_active = false
	_drag_action = ""
	if _ghost != null:
		_ghost.visible = false


func _input(event: InputEvent) -> void:
	if not _drag_active:
		return
	if event is InputEventMouseMotion:
		if _ghost != null:
			_ghost.global_position = get_global_mouse_position() + Vector2(12, -28)
		_economy_drop.modulate = (
			Color(1.15, 1.1, 0.75, 1.0)
			if _pointer_over_drop()
			else Color(1, 1, 1, 1)
		)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var action := _drag_action
			var over := _pointer_over_drop()
			_economy_drop.modulate = Color(1, 1, 1, 1)
			_clear_drag()
			if over:
				if action == "supply":
					_on_supply_pressed()
				elif action == "age":
					_on_age_pressed()


func _pointer_over_drop() -> bool:
	if not _economy_panel.visible:
		return false
	return _economy_drop.get_global_rect().has_point(get_global_mouse_position())


func _on_node_pressed(node_id: int) -> void:
	var run := RunSession.active
	if run == null or run.outcome != RunState.Outcome.ONGOING:
		return
	if not run.is_reachable(node_id):
		return
	var node := run.graph.get_node(node_id)
	if node == null:
		return
	if node.type == RunGraph.NodeType.ECONOMY:
		_economy_node_id = node_id
		_economy_panel.visible = true
		_refresh()
		return
	if node.is_battle():
		if not RunSession.enter_battle_node(node_id):
			return
		get_tree().change_scene_to_file(RunSession.MATCH_SCENE)


func _on_supply_pressed() -> void:
	if _economy_node_id < 0:
		return
	if RunSession.complete_economy_node(_economy_node_id, false):
		_economy_node_id = -1
		_economy_panel.visible = false
		_refresh()


func _on_age_pressed() -> void:
	if _economy_node_id < 0:
		return
	if RunSession.complete_economy_node(_economy_node_id, true):
		_economy_node_id = -1
		_economy_panel.visible = false
		_refresh()


func _on_restart_pressed() -> void:
	RunSession.begin_run()
	_economy_node_id = -1
	_economy_panel.visible = false
	_rebuild_graph()
	_refresh()


func _on_menu_pressed() -> void:
	RunSession.clear_run()
	get_tree().change_scene_to_file(RunSession.MENU_SCENE)
