class_name ContentCatalog
extends RefCounted
## 绿场内容表：AOE4 建筑名册（法兰克优先地标）+ 法兰克风黑暗→封建兵种、掠夺者、主城、据点。


static func def_for_kind(kind: EntityDef.Kind) -> EntityDef:
	match kind:
		EntityDef.Kind.TOWN_HALL:
			return town_hall()
		EntityDef.Kind.OUTPOST:
			return outpost()
		EntityDef.Kind.GOLD_MINE:
			return gold_mine()
		EntityDef.Kind.ARROW_TOWER:
			return arrow_tower()
		EntityDef.Kind.SPEARMAN:
			return spearman()
		EntityDef.Kind.RAIDER:
			return raider()
		EntityDef.Kind.ARCHER:
			return archer()
		EntityDef.Kind.MAN_AT_ARMS:
			return man_at_arms()
		EntityDef.Kind.HORSEMAN:
			return horseman()
		EntityDef.Kind.BATTERING_RAM:
			return battering_ram()
		EntityDef.Kind.HOUSE:
			return house()
		EntityDef.Kind.FARM:
			return farm()
		EntityDef.Kind.MILL:
			return mill()
		EntityDef.Kind.LUMBER_CAMP:
			return lumber_camp()
		EntityDef.Kind.BARRACKS:
			return barracks()
		EntityDef.Kind.ARCHERY_RANGE:
			return archery_range()
		EntityDef.Kind.STABLE:
			return stable()
		EntityDef.Kind.SIEGE_WORKSHOP:
			return siege_workshop()
		EntityDef.Kind.BLACKSMITH:
			return blacksmith()
		EntityDef.Kind.MARKET:
			return market()
		EntityDef.Kind.MONASTERY:
			return monastery()
		EntityDef.Kind.UNIVERSITY:
			return university()
		EntityDef.Kind.KEEP:
			return keep()
		EntityDef.Kind.PALISADE_WALL:
			return palisade_wall()
		EntityDef.Kind.PALISADE_GATE:
			return palisade_gate()
		EntityDef.Kind.STONE_WALL:
			return stone_wall()
		EntityDef.Kind.STONE_GATE:
			return stone_gate()
		EntityDef.Kind.DOCK:
			return dock()
		EntityDef.Kind.LANDMARK_CHAMBER:
			return landmark_chamber()
		EntityDef.Kind.LANDMARK_CAVALRY_SCHOOL:
			return landmark_cavalry_school()
		_:
			return spearman()


## 经营栏可建造建筑（不含兵种、主城、敌方前哨）。兵种由军事建筑绑定小队产出。
static func buildable_building_kinds() -> Array[EntityDef.Kind]:
	return [
		EntityDef.Kind.HOUSE,
		EntityDef.Kind.FARM,
		EntityDef.Kind.MILL,
		EntityDef.Kind.LUMBER_CAMP,
		EntityDef.Kind.GOLD_MINE,
		EntityDef.Kind.BARRACKS,
		EntityDef.Kind.ARCHERY_RANGE,
		EntityDef.Kind.STABLE,
		EntityDef.Kind.SIEGE_WORKSHOP,
		EntityDef.Kind.BLACKSMITH,
		EntityDef.Kind.MARKET,
		EntityDef.Kind.MONASTERY,
		EntityDef.Kind.UNIVERSITY,
		EntityDef.Kind.ARROW_TOWER,
		EntityDef.Kind.KEEP,
		EntityDef.Kind.PALISADE_WALL,
		EntityDef.Kind.PALISADE_GATE,
		EntityDef.Kind.STONE_WALL,
		EntityDef.Kind.STONE_GATE,
		EntityDef.Kind.DOCK,
		EntityDef.Kind.LANDMARK_CHAMBER,
		EntityDef.Kind.LANDMARK_CAVALRY_SCHOOL,
	]


## 军事建筑 → 绑定性小队（按建造时时代）。不再单独购买兵种。
## age: 1=黑暗 2=封建（与 MatchState.Age / RunState.Age 一致）。
static func squad_for_building(kind: EntityDef.Kind, age: int) -> Array[EntityDef.Kind]:
	var out: Array[EntityDef.Kind] = []
	match kind:
		EntityDef.Kind.BARRACKS:
			out.append(EntityDef.Kind.SPEARMAN)
			out.append(EntityDef.Kind.SPEARMAN)
			if age >= 2:
				out.append(EntityDef.Kind.MAN_AT_ARMS)
			else:
				out.append(EntityDef.Kind.SPEARMAN)
		EntityDef.Kind.ARCHERY_RANGE:
			out.append(EntityDef.Kind.ARCHER)
			out.append(EntityDef.Kind.ARCHER)
			out.append(EntityDef.Kind.ARCHER)
		EntityDef.Kind.STABLE:
			out.append(EntityDef.Kind.HORSEMAN)
			out.append(EntityDef.Kind.HORSEMAN)
		EntityDef.Kind.SIEGE_WORKSHOP:
			out.append(EntityDef.Kind.BATTERING_RAM)
		EntityDef.Kind.KEEP:
			out.append(EntityDef.Kind.ARCHER)
		EntityDef.Kind.LANDMARK_CAVALRY_SCHOOL:
			out.append(EntityDef.Kind.HORSEMAN)
			out.append(EntityDef.Kind.HORSEMAN)
		_:
			pass
	return out


static func squad_population_cost(kind: EntityDef.Kind, age: int) -> int:
	var total := 0
	for unit_kind in squad_for_building(kind, age):
		total += def_for_kind(unit_kind).population_cost
	return total


static func squad_summary(kind: EntityDef.Kind, age: int) -> String:
	var squad := squad_for_building(kind, age)
	if squad.is_empty():
		return ""
	var counts: Dictionary = {}
	var order: Array[EntityDef.Kind] = []
	for unit_kind in squad:
		if not counts.has(unit_kind):
			order.append(unit_kind)
			counts[unit_kind] = 0
		counts[unit_kind] = int(counts[unit_kind]) + 1
	var parts: PackedStringArray = []
	for unit_kind in order:
		var def := def_for_kind(unit_kind)
		parts.append("%s×%d" % [def.display_name, int(counts[unit_kind])])
	return "小队 " + "、".join(parts)


## 经济建筑回合产出说明（项目仅金/木；食物/石材映射到现有资源）。
static func income_summary(def: EntityDef) -> String:
	if def == null:
		return ""
	var parts: PackedStringArray = []
	if def.gold_income > 0:
		parts.append("+金%d" % def.gold_income)
	if def.wood_income > 0:
		parts.append("+木%d" % def.wood_income)
	if def.population_bonus > 0:
		parts.append("人口上限+%d" % def.population_bonus)
	match def.kind:
		EntityDef.Kind.FARM, EntityDef.Kind.MILL:
			if not parts.is_empty():
				return "食物→金 · " + " ".join(parts)
		EntityDef.Kind.GOLD_MINE:
			if not parts.is_empty():
				return "金/石→木 · " + " ".join(parts)
		EntityDef.Kind.MARKET, EntityDef.Kind.LANDMARK_CHAMBER:
			if not parts.is_empty():
				return "贸易 · " + " ".join(parts)
		EntityDef.Kind.LUMBER_CAMP:
			if not parts.is_empty():
				return "伐木 · " + " ".join(parts)
		EntityDef.Kind.HOUSE:
			if not parts.is_empty():
				return "仅人口 · " + " ".join(parts)
		_:
			pass
	return " ".join(parts)


static func town_hall() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.TOWN_HALL
	def.display_name = "城镇中心"
	def.short_label = "城"
	def.max_hp = 40
	## 类帝国时代：主城驻防弓矢，对附近敌军远程打击。
	def.attack = 2
	def.attack_range = 3.2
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
	var def := _building_base(EntityDef.Kind.GOLD_MINE, "采矿营", "矿", 16)
	def.gold_cost = 40
	def.wood_cost = 15
	def.population_cost = 1
	## 金矿脉 + 石材 stub（项目无石资源，石→木）。
	def.gold_income = 12
	def.wood_income = 5
	return _with_icon(def)


static func arrow_tower() -> EntityDef:
	var def := _building_base(EntityDef.Kind.ARROW_TOWER, "箭塔", "塔", 22)
	def.attack = 3
	def.attack_range = 3.0
	def.gold_cost = 35
	def.wood_cost = 25
	def.population_cost = 1
	return _with_icon(def)


static func house() -> EntityDef:
	var def := _building_base(EntityDef.Kind.HOUSE, "房屋", "房", 14)
	def.gold_cost = 25
	def.wood_cost = 0
	def.population_cost = 0
	def.population_bonus = 2
	return _with_icon(def)


static func farm() -> EntityDef:
	var def := _building_base(EntityDef.Kind.FARM, "农田", "田", 12)
	def.gold_cost = 20
	def.wood_cost = 10
	def.population_cost = 0
	## AOE4 食物 → 项目仅有金/木：食物 stub 映射为金。
	def.gold_income = 5
	return _with_icon(def)


static func mill() -> EntityDef:
	var def := _building_base(EntityDef.Kind.MILL, "磨坊", "磨", 16)
	def.gold_cost = 35
	def.wood_cost = 20
	def.population_cost = 1
	## 食物加工 stub → 金。
	def.gold_income = 8
	return _with_icon(def)


static func lumber_camp() -> EntityDef:
	var def := _building_base(EntityDef.Kind.LUMBER_CAMP, "伐木场", "木", 16)
	def.gold_cost = 30
	def.wood_cost = 15
	def.population_cost = 1
	def.wood_income = 10
	return _with_icon(def)


static func barracks() -> EntityDef:
	var def := _building_base(EntityDef.Kind.BARRACKS, "兵营", "兵", 24)
	def.gold_cost = 45
	def.wood_cost = 20
	def.population_cost = 0
	return _with_icon(def)


static func archery_range() -> EntityDef:
	var def := _building_base(EntityDef.Kind.ARCHERY_RANGE, "靶场", "弓营", 22)
	def.gold_cost = 50
	def.wood_cost = 30
	def.population_cost = 0
	return _with_icon(def)


static func stable() -> EntityDef:
	var def := _building_base(EntityDef.Kind.STABLE, "马厩", "厩", 22)
	def.gold_cost = 55
	def.wood_cost = 35
	def.population_cost = 0
	return _with_icon(def)


static func siege_workshop() -> EntityDef:
	var def := _building_base(EntityDef.Kind.SIEGE_WORKSHOP, "攻城器厂", "器", 24)
	def.gold_cost = 60
	def.wood_cost = 40
	def.population_cost = 0
	return _with_icon(def)


static func blacksmith() -> EntityDef:
	var def := _building_base(EntityDef.Kind.BLACKSMITH, "铁匠铺", "铁", 20)
	def.gold_cost = 40
	def.wood_cost = 30
	def.population_cost = 0
	return _with_icon(def)


static func market() -> EntityDef:
	var def := _building_base(EntityDef.Kind.MARKET, "市场", "市", 18)
	def.gold_cost = 45
	def.wood_cost = 25
	def.population_cost = 0
	## 贸易金 stub。
	def.gold_income = 6
	return _with_icon(def)


static func monastery() -> EntityDef:
	var def := _building_base(EntityDef.Kind.MONASTERY, "修道院", "修", 20)
	def.gold_cost = 50
	def.wood_cost = 30
	def.population_cost = 0
	return _with_icon(def)


static func university() -> EntityDef:
	var def := _building_base(EntityDef.Kind.UNIVERSITY, "大学", "学", 20)
	def.gold_cost = 55
	def.wood_cost = 40
	def.population_cost = 0
	return _with_icon(def)


static func keep() -> EntityDef:
	var def := _building_base(EntityDef.Kind.KEEP, "城堡", "堡", 32)
	def.attack = 4
	def.attack_range = 3.5
	def.gold_cost = 70
	def.wood_cost = 40
	def.population_cost = 1
	def.is_structure_target = true
	return _with_icon(def)


static func palisade_wall() -> EntityDef:
	var def := _building_base(EntityDef.Kind.PALISADE_WALL, "木墙", "墙", 30)
	def.gold_cost = 10
	def.wood_cost = 25
	def.population_cost = 0
	def.is_structure_target = true
	return _with_icon(def)


static func palisade_gate() -> EntityDef:
	var def := _building_base(EntityDef.Kind.PALISADE_GATE, "木门", "门", 28)
	def.gold_cost = 15
	def.wood_cost = 30
	def.population_cost = 0
	def.is_structure_target = true
	return _with_icon(def)


static func stone_wall() -> EntityDef:
	var def := _building_base(EntityDef.Kind.STONE_WALL, "石墙", "石墙", 45)
	def.gold_cost = 25
	def.wood_cost = 10
	def.population_cost = 0
	def.is_structure_target = true
	return _with_icon(def)


static func stone_gate() -> EntityDef:
	var def := _building_base(EntityDef.Kind.STONE_GATE, "石门", "石门", 40)
	def.gold_cost = 35
	def.wood_cost = 15
	def.population_cost = 0
	def.is_structure_target = true
	return _with_icon(def)


static func dock() -> EntityDef:
	var def := _building_base(EntityDef.Kind.DOCK, "码头", "码", 20)
	def.gold_cost = 40
	def.wood_cost = 40
	def.population_cost = 0
	## 陆战原型 stub：无海军，仅占格耐久。
	return _with_icon(def)


static func landmark_chamber() -> EntityDef:
	var def := _building_base(EntityDef.Kind.LANDMARK_CHAMBER, "商会厅", "地标", 48)
	def.gold_cost = 80
	def.wood_cost = 40
	def.population_cost = 0
	def.gold_income = 10
	def.is_structure_target = true
	return _with_icon(def)


static func landmark_cavalry_school() -> EntityDef:
	var def := _building_base(EntityDef.Kind.LANDMARK_CAVALRY_SCHOOL, "骑兵学院", "地标", 48)
	def.attack = 2
	def.attack_range = 2.8
	def.gold_cost = 90
	def.wood_cost = 50
	def.population_cost = 0
	def.is_structure_target = true
	return _with_icon(def)


static func spearman() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.SPEARMAN
	def.display_name = "矛兵"
	def.short_label = "矛"
	def.max_hp = 12
	def.attack = 3
	def.attack_range = 0.9
	def.move_speed = 1.85
	def.gold_cost = 12
	def.wood_cost = 0
	def.population_cost = 1
	return _with_icon(def)


static func archer() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.ARCHER
	def.display_name = "弓箭手"
	def.short_label = "弓"
	def.max_hp = 9
	def.attack = 2
	def.attack_range = 3.1
	def.move_speed = 1.55
	def.gold_cost = 18
	def.wood_cost = 12
	def.population_cost = 1
	return _with_icon(def)


static func man_at_arms() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.MAN_AT_ARMS
	def.display_name = "甲胄兵"
	def.short_label = "甲"
	def.max_hp = 18
	def.attack = 4
	def.attack_range = 0.9
	def.move_speed = 1.5
	def.gold_cost = 28
	def.wood_cost = 8
	def.population_cost = 1
	return _with_icon(def)


static func horseman() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.HORSEMAN
	def.display_name = "骑手"
	def.short_label = "骑"
	def.max_hp = 14
	def.attack = 4
	def.attack_range = 0.9
	def.move_speed = 2.4
	def.gold_cost = 35
	def.wood_cost = 12
	def.population_cost = 1
	return _with_icon(def)


static func battering_ram() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.BATTERING_RAM
	def.display_name = "冲车"
	def.short_label = "车"
	def.max_hp = 28
	def.attack = 5
	def.attack_range = 0.85
	def.move_speed = 0.95
	def.gold_cost = 40
	def.wood_cost = 30
	def.population_cost = 2
	return _with_icon(def)


static func raider() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.RAIDER
	def.display_name = "掠夺者"
	def.short_label = "掠"
	def.max_hp = 8
	def.attack = 1
	def.attack_range = 0.85
	def.move_speed = 2.05
	def.population_cost = 0
	return _with_icon(def)


static func _building_base(kind: EntityDef.Kind, name: String, label: String, hp: int) -> EntityDef:
	var def := EntityDef.new()
	def.kind = kind
	def.display_name = name
	def.short_label = label
	def.max_hp = hp
	def.attack = 0
	def.attack_range = 0.0
	def.move_speed = 0.0
	def.is_building = true
	return def


static func _with_icon(def: EntityDef) -> EntityDef:
	def.icon_path = IconCatalog.path_for_kind(def.kind)
	return def
