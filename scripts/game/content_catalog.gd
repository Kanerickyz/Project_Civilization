class_name ContentCatalog
extends RefCounted
## 绿场最小内容表：金矿、箭塔、矛兵、掠夺者、主城、据点。


static func town_hall() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.TOWN_HALL
	def.display_name = "主城"
	def.short_label = "城"
	def.max_hp = 40
	def.attack = 0
	def.attack_range = 0.0
	def.move_speed = 0.0
	def.population_cost = 0
	def.is_building = true
	def.is_structure_target = true
	return _with_icon(def)


static func outpost() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.OUTPOST
	def.display_name = "前哨"
	def.short_label = "哨"
	def.max_hp = 28
	def.attack = 0
	def.attack_range = 0.0
	def.move_speed = 0.0
	def.population_cost = 0
	def.is_building = true
	def.is_structure_target = true
	return _with_icon(def)


static func gold_mine() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.GOLD_MINE
	def.display_name = "金矿"
	def.short_label = "矿"
	def.max_hp = 16
	def.attack = 0
	def.attack_range = 0.0
	def.move_speed = 0.0
	def.gold_cost = 40
	def.wood_cost = 15
	def.population_cost = 1
	def.gold_income = 15
	def.is_building = true
	return _with_icon(def)


static func arrow_tower() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.ARROW_TOWER
	def.display_name = "箭塔"
	def.short_label = "塔"
	def.max_hp = 22
	def.attack = 3
	def.attack_range = 3.0
	def.move_speed = 0.0
	def.gold_cost = 35
	def.wood_cost = 25
	def.population_cost = 1
	def.is_building = true
	return _with_icon(def)


static func spearman() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.SPEARMAN
	def.display_name = "矛兵"
	def.short_label = "矛"
	def.max_hp = 14
	def.attack = 4
	def.attack_range = 0.95
	def.move_speed = 1.75
	def.gold_cost = 25
	def.wood_cost = 0
	def.population_cost = 1
	return _with_icon(def)


static func raider() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.RAIDER
	def.display_name = "掠夺者"
	def.short_label = "掠"
	def.max_hp = 9
	def.attack = 2
	def.attack_range = 0.9
	def.move_speed = 2.15
	def.population_cost = 0
	return _with_icon(def)


static func _with_icon(def: EntityDef) -> EntityDef:
	def.icon_path = IconCatalog.path_for_kind(def.kind)
	return def
