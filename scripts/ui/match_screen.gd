extends Control
## 战斗节点 HUD：经营/部署/自动战；远征胜负回图。


@onready var _board: FlatBoardView = %FlatBoardView
@onready var _phase_label: Label = %PhaseLabel
@onready var _gold_icon: TextureRect = %GoldIcon
@onready var _gold_label: Label = %GoldLabel
@onready var _wood_icon: TextureRect = %WoodIcon
@onready var _wood_label: Label = %WoodLabel
@onready var _pop_label: Label = %PopLabel
@onready var _hint_label: Label = %HintLabel
@onready var _result_label: Label = %ResultLabel
@onready var _btn_spear: Button = %BuySpearman
@onready var _btn_archer: Button = %BuyArcher
@onready var _btn_maa: Button = %BuyManAtArms
@onready var _btn_horse: Button = %BuyHorseman
@onready var _btn_ram: Button = %BuyRam
@onready var _btn_mine: Button = %BuyGoldMine
@onready var _btn_tower: Button = %BuyTower
@onready var _btn_age: Button = %AgeUp
@onready var _btn_deploy: Button = %ToDeploy
@onready var _btn_battle: Button = %StartBattle
@onready var _btn_next: Button = %NextRound
@onready var _btn_restart: Button = %Restart
@onready var _btn_return: Button = %ReturnMap
@onready var _btn_menu: Button = %BackMenu
@onready var _background: ColorRect = $Background

var _match: MatchController
var _drag_kind: EntityDef.Kind = EntityDef.Kind.SPEARMAN
var _drag_active: bool = false
var _ghost: TextureRect = null


func _ready() -> void:
	UiTheme.apply(self)
	UiTheme.style_background(_background)
	UiTheme.style_label(_phase_label)
	UiTheme.style_label(_gold_label)
	UiTheme.style_label(_wood_label)
	UiTheme.style_label(_pop_label, true)
	UiTheme.style_label(_hint_label, true)
	UiTheme.style_label(_result_label)
	_style_action_buttons()
	_match = MatchController.new()
	_match.name = "MatchController"
	add_child(_match)
	_apply_icons()
	_wire_build_buttons()
	_board.cell_pressed.connect(_on_cell_pressed)
	_match.state_changed.connect(_refresh)
	_match.battle_tick_advanced.connect(_refresh)
	_btn_age.pressed.connect(func() -> void: _match.try_age_up())
	_btn_deploy.pressed.connect(_match.begin_deploy_from_economy)
	_btn_battle.pressed.connect(_match.start_battle)
	_btn_next.pressed.connect(_match.continue_after_battle)
	_btn_restart.pressed.connect(_match.restart_match)
	_btn_return.pressed.connect(_on_return_pressed)
	_btn_menu.pressed.connect(_on_menu_pressed)
	_refresh()


func _style_action_buttons() -> void:
	for btn in [_btn_spear, _btn_archer, _btn_maa, _btn_horse, _btn_ram, _btn_mine, _btn_tower]:
		UiTheme.style_button(btn, UiTheme.Role.TERTIARY, 42.0)
	UiTheme.style_button(_btn_age, UiTheme.Role.SECONDARY, 44.0)
	UiTheme.style_button(_btn_deploy, UiTheme.Role.SECONDARY, 48.0)
	UiTheme.style_button(_btn_battle, UiTheme.Role.PRIMARY, 52.0)
	UiTheme.style_button(_btn_next, UiTheme.Role.SECONDARY, 44.0)
	UiTheme.style_button(_btn_restart, UiTheme.Role.SECONDARY, 44.0)
	UiTheme.style_button(_btn_return, UiTheme.Role.PRIMARY, 48.0)
	UiTheme.style_button(_btn_menu, UiTheme.Role.DANGER, 44.0)


func _wire_build_buttons() -> void:
	_bind_build(_btn_spear, EntityDef.Kind.SPEARMAN)
	_bind_build(_btn_archer, EntityDef.Kind.ARCHER)
	_bind_build(_btn_maa, EntityDef.Kind.MAN_AT_ARMS)
	_bind_build(_btn_horse, EntityDef.Kind.HORSEMAN)
	_bind_build(_btn_ram, EntityDef.Kind.BATTERING_RAM)
	_bind_build(_btn_mine, EntityDef.Kind.GOLD_MINE)
	_bind_build(_btn_tower, EntityDef.Kind.ARROW_TOWER)


func _bind_build(button: Button, kind: EntityDef.Kind) -> void:
	button.pressed.connect(func() -> void: _match.select_build(kind))
	button.button_down.connect(_begin_build_drag.bind(kind))


func _apply_icons() -> void:
	_gold_icon.texture = IconCatalog.texture(IconCatalog.GOLD)
	_wood_icon.texture = IconCatalog.texture(IconCatalog.WOOD)
	_set_button_icon(_btn_spear, EntityDef.Kind.SPEARMAN)
	_set_button_icon(_btn_archer, EntityDef.Kind.ARCHER)
	_set_button_icon(_btn_maa, EntityDef.Kind.MAN_AT_ARMS)
	_set_button_icon(_btn_horse, EntityDef.Kind.HORSEMAN)
	_set_button_icon(_btn_ram, EntityDef.Kind.BATTERING_RAM)
	_set_button_icon(_btn_mine, EntityDef.Kind.GOLD_MINE)
	_set_button_icon(_btn_tower, EntityDef.Kind.ARROW_TOWER)


func _set_button_icon(button: Button, kind: EntityDef.Kind) -> void:
	var tex := IconCatalog.texture_for_kind(kind)
	if tex == null:
		return
	button.icon = tex
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 24)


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
	_gold_label.text = str(st.gold)
	_wood_label.text = str(st.wood)
	_pop_label.text = "人口 %d/%d" % [st.population, MatchState.POPULATION_CAP]
	var selected := _match.def_for_kind(_match.selected_kind)
	_hint_label.text = "%s · 选中：%s（金%d 木%d）· 可拖到棋盘" % [
		_match.goal_hint(), selected.display_name, selected.gold_cost, selected.wood_cost
	]
	if st.phase == MatchState.Phase.BATTLE:
		_hint_label.text = "%s · 自动战 %.1fs / %.0fs" % [
			_match.goal_hint(), st.battle_time, MatchState.BATTLE_TIME_LIMIT
		]
	_result_label.text = st.result_text
	var buildable := st.phase == MatchState.Phase.ECONOMY or st.phase == MatchState.Phase.DEPLOY
	_btn_spear.disabled = not buildable or not st.can_build_kind(EntityDef.Kind.SPEARMAN)
	_btn_archer.disabled = not buildable or not st.can_build_kind(EntityDef.Kind.ARCHER)
	_btn_maa.disabled = not buildable or not st.can_build_kind(EntityDef.Kind.MAN_AT_ARMS)
	_btn_horse.disabled = not buildable or not st.can_build_kind(EntityDef.Kind.HORSEMAN)
	_btn_ram.disabled = not buildable or not st.can_build_kind(EntityDef.Kind.BATTERING_RAM)
	_btn_mine.disabled = not buildable or not st.can_build_kind(EntityDef.Kind.GOLD_MINE)
	_btn_tower.disabled = not buildable or not st.can_build_kind(EntityDef.Kind.ARROW_TOWER)
	_btn_age.disabled = not buildable or not st.can_age_up()
	_btn_age.text = "升时代(%d/%d)" % [MatchState.AGE_UP_GOLD, MatchState.AGE_UP_WOOD]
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


func _on_cell_pressed(cell: Vector2i) -> void:
	_match.try_place_at(cell)


func _on_return_pressed() -> void:
	_match.return_to_run_map()


func _on_menu_pressed() -> void:
	RunSession.clear_run()
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
