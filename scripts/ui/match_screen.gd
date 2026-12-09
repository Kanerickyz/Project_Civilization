extends Control
## 战斗节点 HUD：经营/部署/自动战；远征胜负回图。
## 兵力来自军事建筑绑定小队，不再逐个买兵。


@onready var _board: FlatBoardView = %FlatBoardView
@onready var _phase_label: Label = %PhaseLabel
@onready var _food_icon: TextureRect = %FoodIcon
@onready var _food_label: Label = %FoodLabel
@onready var _gold_icon: TextureRect = %GoldIcon
@onready var _gold_label: Label = %GoldLabel
@onready var _wood_icon: TextureRect = %WoodIcon
@onready var _wood_label: Label = %WoodLabel
@onready var _pop_label: Label = %PopLabel
@onready var _hint_label: Label = %HintLabel
@onready var _result_label: Label = %ResultLabel
@onready var _unit_row: HBoxContainer = $RootVBox/UnitRow
@onready var _build_grid: GridContainer = %BuildGrid
@onready var _btn_age: Button = %AgeUp
@onready var _btn_deploy: Button = %ToDeploy
@onready var _btn_battle: Button = %StartBattle
@onready var _btn_next: Button = %NextRound
@onready var _btn_restart: Button = %Restart
@onready var _btn_return: Button = %ReturnMap
@onready var _btn_menu: Button = %BackMenu
@onready var _background: ColorRect = $Background

var _match: MatchController
var _drag_kind: EntityDef.Kind = EntityDef.Kind.HOUSE
var _drag_active: bool = false
var _ghost: TextureRect = null
var _building_buttons: Dictionary = {} # Kind -> Button


func _ready() -> void:
	UiTheme.apply(self)
	UiTheme.style_background(_background)
	UiTheme.style_label(_phase_label)
	UiTheme.style_label(_food_label)
	UiTheme.style_label(_gold_label)
	UiTheme.style_label(_wood_label)
	UiTheme.style_label(_pop_label, true)
	UiTheme.style_label(_hint_label, true)
	UiTheme.style_label(_result_label)
	_unit_row.visible = false
	_match = MatchController.new()
	_match.name = "MatchController"
	add_child(_match)
	_build_building_buttons()
	_style_action_buttons()
	_apply_icons()
	_board.cell_pressed.connect(_on_cell_pressed)
	_match.state_changed.connect(_refresh)
	_match.battle_tick_advanced.connect(_refresh)
	_match.combat_hits.connect(_on_combat_hits)
	_btn_age.pressed.connect(func() -> void: _match.try_age_up())
	_btn_deploy.pressed.connect(_match.begin_deploy_from_economy)
	_btn_battle.pressed.connect(_match.start_battle)
	_btn_next.pressed.connect(_match.continue_after_battle)
	_btn_restart.pressed.connect(_match.restart_match)
	_btn_return.pressed.connect(_on_return_pressed)
	_btn_menu.pressed.connect(_on_menu_pressed)
	_refresh()


func _style_action_buttons() -> void:
	for btn in _building_buttons.values():
		UiTheme.style_button(btn, UiTheme.Role.TERTIARY, 40.0)
	UiTheme.style_button(_btn_age, UiTheme.Role.SECONDARY, 44.0)
	UiTheme.style_button(_btn_deploy, UiTheme.Role.SECONDARY, 48.0)
	UiTheme.style_button(_btn_battle, UiTheme.Role.PRIMARY, 52.0)
	UiTheme.style_button(_btn_next, UiTheme.Role.SECONDARY, 44.0)
	UiTheme.style_button(_btn_restart, UiTheme.Role.SECONDARY, 44.0)
	UiTheme.style_button(_btn_return, UiTheme.Role.PRIMARY, 48.0)
	UiTheme.style_button(_btn_menu, UiTheme.Role.DANGER, 44.0)


func _build_building_buttons() -> void:
	for child in _build_grid.get_children():
		child.queue_free()
	_building_buttons.clear()
	for kind in ContentCatalog.buildable_building_kinds():
		var def := ContentCatalog.def_for_kind(kind)
		var btn := Button.new()
		btn.text = _button_label_for(kind, def, MatchState.Age.DARK)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 40)
		btn.add_theme_font_size_override("font_size", 11)
		_build_grid.add_child(btn)
		_building_buttons[kind] = btn
		_bind_build(btn, kind)
		_set_button_icon(btn, kind)


func _button_label_for(kind: EntityDef.Kind, def: EntityDef, age: int) -> String:
	var squad := ContentCatalog.squad_summary(kind, age)
	if not squad.is_empty():
		return "%s·队" % def.display_name
	var yield_bits: PackedStringArray = []
	if def.food_income > 0:
		yield_bits.append("食%d" % def.food_income)
	if def.gold_income > 0:
		yield_bits.append("金%d" % def.gold_income)
	if def.wood_income > 0:
		yield_bits.append("木%d" % def.wood_income)
	if def.population_bonus > 0:
		yield_bits.append("人+%d" % def.population_bonus)
	if yield_bits.is_empty():
		return def.display_name
	return "%s·%s" % [def.display_name, "/".join(yield_bits)]


func _bind_build(button: Button, kind: EntityDef.Kind) -> void:
	button.pressed.connect(func() -> void: _match.select_build(kind))
	button.button_down.connect(_begin_build_drag.bind(kind))


func _apply_icons() -> void:
	_food_icon.texture = IconCatalog.texture(IconCatalog.FOOD)
	_gold_icon.texture = IconCatalog.texture(IconCatalog.GOLD)
	_wood_icon.texture = IconCatalog.texture(IconCatalog.WOOD)
	for kind in _building_buttons.keys():
		_set_button_icon(_building_buttons[kind], kind)


func _set_button_icon(button: Button, kind: EntityDef.Kind) -> void:
	var tex := IconCatalog.texture_for_kind(kind)
	if tex == null:
		return
	button.icon = tex
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 22)


func _begin_build_drag(kind: EntityDef.Kind) -> void:
	var st := _match.state
	if st == null:
		return
	if st.phase != MatchState.Phase.ECONOMY and st.phase != MatchState.Phase.DEPLOY:
		return
	if not st.can_build_kind(kind):
		return
	_drag_kind = kind
	_drag_active = true
	_match.select_build(kind)
	_ensure_ghost(kind)


func _ensure_ghost(kind: EntityDef.Kind) -> void:
	if _ghost == null:
		_ghost = TextureRect.new()
		_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_ghost.custom_minimum_size = Vector2(48, 48)
		_ghost.size = Vector2(48, 48)
		_ghost.z_index = 40
		_ghost.modulate = Color(1, 1, 1, 0.85)
		add_child(_ghost)
	_ghost.texture = IconCatalog.texture_for_kind(kind)
	_ghost.visible = true
	_ghost.global_position = get_global_mouse_position() - Vector2(24, 56)


func _clear_drag() -> void:
	_drag_active = false
	if _ghost != null:
		_ghost.visible = false
	_hint_label.modulate = Color(1, 1, 1, 1)


func _input(event: InputEvent) -> void:
	if not _drag_active:
		return
	if event is InputEventMouseMotion:
		if _ghost != null:
			# Keep ghost above the finger/cursor so counts stay readable.
			_ghost.global_position = get_global_mouse_position() - Vector2(24, 56)
		_hint_label.modulate = (
			Color(1.1, 1.05, 0.7, 1.0) if _board_cell_under_pointer().x >= 0 else Color(1, 1, 1, 1)
		)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var cell := _board_cell_under_pointer()
			_clear_drag()
			if cell.x >= 0:
				_match.select_build(_drag_kind)
				_match.try_place_at(cell)


func _board_cell_under_pointer() -> Vector2i:
	var local := _board.get_local_mouse_position()
	if not Rect2(Vector2.ZERO, _board.size).has_point(local):
		return Vector2i(-1, -1)
	return _board.cell_at_local(local)


func _refresh() -> void:
	_board.set_match_state(_match.state)
	var st := _match.state
	var title := st.run_node_title if st.from_run and not st.run_node_title.is_empty() else "战斗"
	_phase_label.text = "%s · 第 %d 回合 · %s · %s" % [
		title, st.round_index, _match.phase_label(), st.age_label()
	]
	_food_label.text = str(st.food)
	_gold_label.text = str(st.gold)
	_wood_label.text = str(st.wood)
	_pop_label.text = "人口 %d/%d" % [st.population, st.population_cap()]
	var selected := _match.def_for_kind(_match.selected_kind)
	var squad_txt := ContentCatalog.squad_summary(_match.selected_kind, st.age)
	var income_txt := ContentCatalog.income_summary(selected)
	var squad_food := ContentCatalog.squad_food_cost(_match.selected_kind, st.age)
	var cost_txt := _cost_text(selected, squad_food)
	if squad_txt.is_empty():
		if income_txt.is_empty():
			_hint_label.text = "%s · 选中：%s（%s）· 拖到棋盘建造" % [
				_match.goal_hint(), selected.display_name, cost_txt
			]
		else:
			_hint_label.text = "%s · 选中：%s（%s）· 回合末 %s" % [
				_match.goal_hint(),
				selected.display_name,
				cost_txt,
				income_txt,
			]
	else:
		_hint_label.text = "%s · 选中：%s（%s）· %s（自动展开）" % [
			_match.goal_hint(), selected.display_name, cost_txt, squad_txt
		]
	if st.phase == MatchState.Phase.BATTLE:
		_hint_label.text = "%s · 自动战 %.1fs / %.0fs" % [
			_match.goal_hint(), st.battle_time, MatchState.BATTLE_TIME_LIMIT
		]
	if st.result_text.is_empty() and st.phase == MatchState.Phase.ECONOMY and not st.last_income_note.is_empty():
		_result_label.text = st.last_income_note
	else:
		_result_label.text = st.result_text
	var buildable := st.phase == MatchState.Phase.ECONOMY or st.phase == MatchState.Phase.DEPLOY
	for kind in _building_buttons.keys():
		var btn := _building_buttons[kind] as Button
		btn.disabled = not buildable or not st.can_build_kind(kind)
		var def := ContentCatalog.def_for_kind(kind)
		btn.text = _button_label_for(kind, def, st.age)
	_btn_age.disabled = not buildable or not st.can_age_up()
	_btn_age.text = "升时代(金%d)" % MatchState.AGE_UP_GOLD
	_btn_deploy.disabled = st.phase != MatchState.Phase.ECONOMY
	_btn_battle.disabled = st.phase != MatchState.Phase.DEPLOY and st.phase != MatchState.Phase.ECONOMY
	var can_continue := (
		st.phase == MatchState.Phase.RESULT
		and st.result_text.begins_with("本回合结束")
	)
	_btn_next.disabled = not can_continue
	var won := st.phase == MatchState.Phase.RESULT and st.result_text.begins_with("胜利")
	var lost := st.phase == MatchState.Phase.RESULT and st.result_text.begins_with("失败")
	_btn_restart.visible = lost or (st.phase == MatchState.Phase.RESULT and not st.from_run)
	_btn_return.visible = st.from_run and won
	if won and st.from_run and st.run_is_final:
		_btn_return.text = "远征胜利·回图"
	elif won and st.from_run:
		_btn_return.text = "回节点图"
	if lost and st.from_run:
		_btn_restart.text = "整局重开"


func _cost_text(def: EntityDef, squad_food: int = 0) -> String:
	var bits: PackedStringArray = []
	var food_need := def.food_cost + maxi(squad_food, 0)
	if food_need > 0:
		bits.append("食%d" % food_need)
	if def.gold_cost > 0:
		bits.append("金%d" % def.gold_cost)
	if def.wood_cost > 0:
		bits.append("木%d" % def.wood_cost)
	if bits.is_empty():
		return "免费"
	return " ".join(bits)


func _on_cell_pressed(cell: Vector2i) -> void:
	_match.try_place_at(cell)


func _on_combat_hits(hits: Array) -> void:
	_board.ingest_combat_hits(hits)


func _on_return_pressed() -> void:
	_match.return_to_run_map()


func _on_menu_pressed() -> void:
	RunSession.clear_run()
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
