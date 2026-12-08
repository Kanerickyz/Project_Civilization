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

var _match: MatchController


func _ready() -> void:
	UiTheme.apply(self)
	_match = MatchController.new()
	_match.name = "MatchController"
	add_child(_match)
	_apply_icons()
	_board.cell_pressed.connect(_on_cell_pressed)
	_match.state_changed.connect(_refresh)
	_match.battle_tick_advanced.connect(_refresh)
	_btn_spear.pressed.connect(func() -> void: _match.select_build(EntityDef.Kind.SPEARMAN))
	_btn_archer.pressed.connect(func() -> void: _match.select_build(EntityDef.Kind.ARCHER))
	_btn_maa.pressed.connect(func() -> void: _match.select_build(EntityDef.Kind.MAN_AT_ARMS))
	_btn_horse.pressed.connect(func() -> void: _match.select_build(EntityDef.Kind.HORSEMAN))
	_btn_ram.pressed.connect(func() -> void: _match.select_build(EntityDef.Kind.BATTERING_RAM))
	_btn_mine.pressed.connect(func() -> void: _match.select_build(EntityDef.Kind.GOLD_MINE))
	_btn_tower.pressed.connect(func() -> void: _match.select_build(EntityDef.Kind.ARROW_TOWER))
	_btn_age.pressed.connect(func() -> void: _match.try_age_up())
	_btn_deploy.pressed.connect(_match.begin_deploy_from_economy)
	_btn_battle.pressed.connect(_match.start_battle)
	_btn_next.pressed.connect(_match.continue_after_battle)
	_btn_restart.pressed.connect(_match.restart_match)
	_btn_return.pressed.connect(_on_return_pressed)
	_btn_menu.pressed.connect(_on_menu_pressed)
	_refresh()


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
	_hint_label.text = "%s · 选中：%s（金%d 木%d）" % [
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
