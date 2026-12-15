extends Control
## 对局 HUD：军队幸存者招兵杀敌；远征节点经营/部署/自动战仍可用。
## 幸存者：虚拟摇杆控军团 + 局内金币招兵；远征：选中军事建筑招募/升级，资源建筑派工。


const VirtualJoystickScript := preload("res://scripts/ui/virtual_joystick.gd")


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
@onready var _build_scroll: ScrollContainer = %BuildScroll
@onready var _build_grid: GridContainer = %BuildGrid
@onready var _age_row: HBoxContainer = $RootVBox/AgeRow
@onready var _action_row: HBoxContainer = $RootVBox/ActionRow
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
var _manage_signature: String = ""
var _joystick: Control = null
var _keyboard_dir: Vector2 = Vector2.ZERO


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
	_match = MatchController.new()
	_match.name = "MatchController"
	add_child(_match)
	_build_building_buttons()
	_style_action_buttons()
	_apply_icons()
	_setup_survivor_joystick()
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


func _setup_survivor_joystick() -> void:
	_joystick = VirtualJoystickScript.new()
	_joystick.name = "SurvivorJoystick"
	_joystick.visible = false
	_joystick.z_index = 20
	_joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick.offset_left = 12.0
	_joystick.offset_bottom = -168.0
	_joystick.offset_top = _joystick.offset_bottom - 128.0
	_joystick.offset_right = 140.0
	_joystick.direction_changed.connect(_on_joystick_direction)
	add_child(_joystick)


func _on_joystick_direction(dir: Vector2) -> void:
	if _match == null or not _match.state.survivor_mode:
		return
	## 摇杆优先；无摇杆时仍可用键盘。
	if dir.length_squared() > 0.0001:
		_match.set_army_move_dir(dir)
	else:
		_match.set_army_move_dir(_keyboard_dir)


func _process(_delta: float) -> void:
	if _match == null or not _match.state.survivor_mode:
		return
	if _match.state.phase != MatchState.Phase.BATTLE:
		return
	var key := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		key.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		key.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		key.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		key.y -= 1.0
	if key.length_squared() > 1.0:
		key = key.normalized()
	if not key.is_equal_approx(_keyboard_dir):
		_keyboard_dir = key
		var stick := Vector2.ZERO
		if _joystick != null and _joystick.has_method("get_direction"):
			stick = _joystick.call("get_direction") as Vector2
		if stick.length_squared() < 0.0001:
			_match.set_army_move_dir(_keyboard_dir)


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
		return "%s·招" % def.display_name
	var yield_bits: PackedStringArray = []
	if def.food_income > 0:
		yield_bits.append("食%d" % def.food_income)
	if def.gold_income > 0:
		yield_bits.append("金%d" % def.gold_income)
	if def.wood_income > 0:
		yield_bits.append("木%d" % def.wood_income)
	if def.population_bonus > 0:
		yield_bits.append("人+%d" % def.population_bonus)
	if ContentCatalog.is_resource_workplace(kind):
		return "%s·派工" % def.display_name if yield_bits.is_empty() else "%s·%s×民" % [
			def.display_name, "/".join(yield_bits)
		]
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
	if st.survivor_mode:
		_refresh_survivor(st)
		return
	if _joystick != null:
		_joystick.visible = false
	var title := st.run_node_title if st.from_run and not st.run_node_title.is_empty() else "战斗"
	_phase_label.text = "%s · 第 %d 回合 · %s · %s" % [
		title, st.round_index, _match.phase_label(), st.age_label()
	]
	_food_label.text = str(st.food)
	_gold_label.text = str(st.gold)
	_wood_label.text = str(st.wood)
	_pop_label.text = "人口 %d/%d · 民闲%d" % [
		st.population, st.population_cap(), st.idle_villagers
	]
	_refresh_hint(st)
	_rebuild_manage_row(st)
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


func _refresh_survivor(st: MatchState) -> void:
	var title := st.run_node_title if not st.run_node_title.is_empty() else "军队征战"
	var living := st.count_living_player_army()
	_phase_label.text = "%s · %s · %.0fs · 击杀 %d" % [
		title, _match.phase_label(), st.battle_time, st.kill_count
	]
	_food_label.text = "—"
	_gold_label.text = str(st.gold)
	_wood_label.text = "—"
	_pop_label.text = "存活 %d · 编制 %d/%d" % [living, st.population, st.population_cap()]
	_refresh_hint(st)
	_rebuild_survivor_recruit_row(st)
	_result_label.text = st.result_text
	_build_scroll.visible = false
	_build_grid.visible = false
	_age_row.visible = false
	_action_row.visible = false
	for kind in _building_buttons.keys():
		var btn := _building_buttons[kind] as Button
		btn.visible = false
		btn.disabled = true
	_btn_age.visible = false
	_btn_deploy.visible = false
	_btn_battle.visible = false
	_btn_next.visible = false
	_btn_return.visible = false
	var fighting := st.phase == MatchState.Phase.BATTLE
	if _joystick != null:
		_joystick.visible = fighting
	var lost := st.phase == MatchState.Phase.RESULT and st.result_text.begins_with("失败")
	_btn_restart.visible = lost
	_btn_restart.text = "再来一局"
	_food_icon.modulate = Color(1, 1, 1, 0.35)
	_wood_icon.modulate = Color(1, 1, 1, 0.35)
	_gold_icon.modulate = Color(1, 1, 1, 1)


func _refresh_hint(st: MatchState) -> void:
	if st.survivor_mode:
		if st.phase == MatchState.Phase.RESULT:
			_hint_label.text = st.result_text
		else:
			_hint_label.text = "%s · 左下摇杆/WASD · 难度 %d" % [
				_match.goal_hint(), st.difficulty
			]
		return
	var building := _match.selected_building()
	if st.phase == MatchState.Phase.BATTLE:
		_hint_label.text = "%s · 自动战 %.1fs / %.0fs" % [
			_match.goal_hint(), st.battle_time, MatchState.BATTLE_TIME_LIMIT
		]
		return
	if building != null:
		_hint_label.text = _building_manage_hint(building, st)
		return
	var selected := _match.def_for_kind(_match.selected_kind)
	var squad_txt := ContentCatalog.squad_summary(_match.selected_kind, st.age)
	var income_txt := ContentCatalog.income_summary(selected)
	var cost_txt := _cost_text(selected)
	if squad_txt.is_empty():
		if income_txt.is_empty():
			_hint_label.text = "%s · 选中：%s（%s）· 拖到棋盘建造 / 点建筑管理" % [
				_match.goal_hint(), selected.display_name, cost_txt
			]
		else:
			_hint_label.text = "%s · 选中：%s（%s）· %s · 点建筑派工" % [
				_match.goal_hint(),
				selected.display_name,
				cost_txt,
				income_txt,
			]
	else:
		_hint_label.text = "%s · 选中：%s（%s）· %s · 建成后点建筑招募" % [
			_match.goal_hint(), selected.display_name, cost_txt, squad_txt
		]


func _building_manage_hint(building: BoardEntity, st: MatchState) -> String:
	var name := building.def.display_name
	if ContentCatalog.is_military_producer(building.def.kind):
		var slots := ContentCatalog.max_roster_slots(building.def.kind)
		if slots > 0:
			return "%s · %s 花名册 %d/%d：%s · 下方招募/升级" % [
				_match.goal_hint(),
				name,
				building.roster.size(),
				slots,
				ContentCatalog.roster_summary(building.roster),
			]
		return "%s · %s 花名册 %d：%s · 可持续招募（食/高级食+金）" % [
			_match.goal_hint(),
			name,
			building.roster.size(),
			ContentCatalog.roster_summary(building.roster),
		]
	if ContentCatalog.is_resource_workplace(building.def.kind):
		var mult := maxi(building.assigned_villagers, 0)
		var food_y := building.def.food_income * mult
		var gold_y := building.def.gold_income * mult
		var wood_y := building.def.wood_income * mult
		return "%s · %s 在岗村民 %d · 产出 食%d 金%d 木%d（基础×村民）· 闲置%d" % [
			_match.goal_hint(), name, mult, food_y, gold_y, wood_y, st.idle_villagers
		]
	if building.def.kind == EntityDef.Kind.TOWN_HALL:
		return "%s · 城镇中心 · 每回合+1村民 · 当前闲置 %d / 在岗 %d" % [
			_match.goal_hint(), st.idle_villagers, st.assigned_villager_total()
		]
	return "%s · 已选 %s" % [_match.goal_hint(), name]


func _rebuild_survivor_recruit_row(st: MatchState) -> void:
	var fighting := st.phase == MatchState.Phase.BATTLE
	var signature := "survivor:%d:%d:%d" % [st.gold, st.population, int(fighting)]
	if signature == _manage_signature and _unit_row.get_child_count() > 0:
		_unit_row.visible = fighting
		for child in _unit_row.get_children():
			if child is Button:
				var kind: EntityDef.Kind = child.get_meta("recruit_kind", EntityDef.Kind.SPEARMAN)
				var cost := ContentCatalog.survivor_gold_cost(kind)
				var unit_def := ContentCatalog.def_for_kind(kind)
				(child as Button).disabled = (
					not fighting
					or st.gold < cost
					or st.population + unit_def.population_cost > st.population_cap()
				)
		return
	_manage_signature = signature
	for child in _unit_row.get_children():
		child.queue_free()
	_unit_row.visible = fighting
	if not fighting:
		return
	for unit_kind in ContentCatalog.survivor_recruit_kinds():
		var unit_def := ContentCatalog.def_for_kind(unit_kind)
		var cost := ContentCatalog.survivor_gold_cost(unit_kind)
		var btn := Button.new()
		btn.text = "%s 金%d" % [unit_def.display_name, cost]
		btn.set_meta("recruit_kind", unit_kind)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 44)
		btn.disabled = (
			st.gold < cost
			or st.population + unit_def.population_cost > st.population_cap()
		)
		_set_button_icon(btn, unit_kind)
		UiTheme.style_button(btn, UiTheme.Role.PRIMARY, 44.0)
		btn.pressed.connect(_match.try_recruit_survivor.bind(unit_kind))
		_unit_row.add_child(btn)


func _rebuild_manage_row(st: MatchState) -> void:
	var building := _match.selected_building()
	var manageable := (
		building != null
		and (st.phase == MatchState.Phase.ECONOMY or st.phase == MatchState.Phase.DEPLOY)
	)
	var signature := "none"
	if manageable:
		signature = "%d:%d:%d:%d:%s" % [
			building.id,
			st.age,
			st.idle_villagers,
			building.assigned_villagers,
			ContentCatalog.roster_summary(building.roster),
		]
		for raw in building.unlocked_kinds:
			signature += "|%d" % int(raw)
	if signature == _manage_signature and _unit_row.get_child_count() > 0:
		_unit_row.visible = manageable
		return
	_manage_signature = signature
	for child in _unit_row.get_children():
		child.queue_free()
	_unit_row.visible = manageable
	if not manageable:
		return
	if ContentCatalog.is_military_producer(building.def.kind):
		for unit_kind in ContentCatalog.trainable_kinds_for_building(building, st.age):
			var unit_def := ContentCatalog.def_for_kind(unit_kind)
			var btn := Button.new()
			btn.text = "招·%s %s" % [unit_def.display_name, _cost_text(unit_def)]
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.custom_minimum_size = Vector2(0, 44)
			btn.disabled = not _can_recruit(st, building, unit_def)
			_set_button_icon(btn, unit_kind)
			UiTheme.style_button(btn, UiTheme.Role.PRIMARY, 44.0)
			btn.pressed.connect(_match.try_recruit_unit.bind(unit_kind))
			_unit_row.add_child(btn)
		var upgrade := ContentCatalog.building_unit_upgrade(building.def.kind)
		if not upgrade.is_empty():
			var up_kind := int(upgrade.get("unit_kind", -1))
			var already := false
			for raw in building.unlocked_kinds:
				if int(raw) == up_kind:
					already = true
					break
			var up_btn := Button.new()
			up_btn.text = str(upgrade.get("label", "升级"))
			up_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			up_btn.custom_minimum_size = Vector2(0, 44)
			up_btn.disabled = already or st.age < int(upgrade.get("min_age", 1)) or not _can_pay(
				st,
				int(upgrade.get("food_cost", 0)),
				int(upgrade.get("gold_cost", 0)),
				int(upgrade.get("wood_cost", 0))
			)
			UiTheme.style_button(up_btn, UiTheme.Role.SECONDARY, 44.0)
			up_btn.pressed.connect(_match.try_upgrade_selected_building)
			_unit_row.add_child(up_btn)
		return
	if ContentCatalog.is_resource_workplace(building.def.kind):
		var assign_btn := Button.new()
		assign_btn.text = "派工+1"
		assign_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		assign_btn.custom_minimum_size = Vector2(0, 44)
		assign_btn.disabled = st.idle_villagers <= 0
		assign_btn.icon = IconCatalog.texture_for_kind(EntityDef.Kind.VILLAGER)
		assign_btn.expand_icon = true
		assign_btn.add_theme_constant_override("icon_max_width", 22)
		UiTheme.style_button(assign_btn, UiTheme.Role.PRIMARY, 44.0)
		assign_btn.pressed.connect(_match.try_assign_villager)
		_unit_row.add_child(assign_btn)
		var unassign_btn := Button.new()
		unassign_btn.text = "撤回-1"
		unassign_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		unassign_btn.custom_minimum_size = Vector2(0, 44)
		unassign_btn.disabled = building.assigned_villagers <= 0
		UiTheme.style_button(unassign_btn, UiTheme.Role.SECONDARY, 44.0)
		unassign_btn.pressed.connect(_match.try_unassign_villager)
		_unit_row.add_child(unassign_btn)


func _can_recruit(st: MatchState, building: BoardEntity, unit_def: EntityDef) -> bool:
	var slots := ContentCatalog.max_roster_slots(building.def.kind)
	if slots > 0 and building.roster.size() >= slots:
		return false
	if st.population + unit_def.population_cost > st.population_cap():
		return false
	return _can_pay(st, unit_def.food_cost, unit_def.gold_cost, unit_def.wood_cost)


func _can_pay(st: MatchState, food_cost: int, gold_cost: int, wood_cost: int) -> bool:
	return st.food >= food_cost and st.gold >= gold_cost and st.wood >= wood_cost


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
