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
		EntityDef.Kind.CROSSBOWMAN:
			return crossbowman()
		EntityDef.Kind.MAN_AT_ARMS:
			return man_at_arms()
		EntityDef.Kind.HORSEMAN:
			return horseman()
		EntityDef.Kind.BATTERING_RAM:
			return battering_ram()
		EntityDef.Kind.MANGONEL:
			return mangonel()
		EntityDef.Kind.NEST_OF_BEES:
			return nest_of_bees()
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
		EntityDef.Kind.VILLAGER:
			return villager()
		_:
			return spearman()


## 经营栏可建造建筑（不含兵种、主城、敌方前哨）。军事单位在建筑内招募。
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


## 军事生产建筑（自动出兵；仍可选中升级 / 手动加招）。
static func is_military_producer(kind: EntityDef.Kind) -> bool:
	match kind:
		EntityDef.Kind.BARRACKS, EntityDef.Kind.ARCHERY_RANGE, EntityDef.Kind.STABLE, \
		EntityDef.Kind.SIEGE_WORKSHOP, EntityDef.Kind.KEEP, EntityDef.Kind.LANDMARK_CAVALRY_SCHOOL:
			return true
		_:
			return false


## 经济建筑：自动收获资源（农田/磨坊/伐木/采矿 + 贸易建筑）。
static func is_economy_building(kind: EntityDef.Kind) -> bool:
	if is_resource_workplace(kind):
		return true
	match kind:
		EntityDef.Kind.MARKET, EntityDef.Kind.LANDMARK_CHAMBER:
			return true
		_:
			return false


## 资源工作点：自动收获基础产量；额外村民仍可倍增。
static func is_resource_workplace(kind: EntityDef.Kind) -> bool:
	match kind:
		EntityDef.Kind.FARM, EntityDef.Kind.MILL, EntityDef.Kind.LUMBER_CAMP, EntityDef.Kind.GOLD_MINE:
			return true
		_:
			return false


## 花名册席位上限。0 = 无上限（可持续招兵，仅受人口与资源约束）。
## 旧自动小队规模仍见 squad_for_building。
static func max_roster_slots(kind: EntityDef.Kind) -> int:
	if is_military_producer(kind):
		return 0
	return 0


## 建筑默认解锁的可训兵种（不含需升级解锁的进阶兵）。
static func default_unlocked_kinds(kind: EntityDef.Kind, age: int) -> Array[EntityDef.Kind]:
	var out: Array[EntityDef.Kind] = []
	match kind:
		EntityDef.Kind.BARRACKS:
			out.append(EntityDef.Kind.SPEARMAN)
		EntityDef.Kind.ARCHERY_RANGE:
			out.append(EntityDef.Kind.ARCHER)
		EntityDef.Kind.STABLE:
			if age >= 2:
				out.append(EntityDef.Kind.HORSEMAN)
		EntityDef.Kind.SIEGE_WORKSHOP:
			if age >= 2:
				out.append(EntityDef.Kind.BATTERING_RAM)
		EntityDef.Kind.KEEP:
			if age >= 2:
				out.append(EntityDef.Kind.ARCHER)
		EntityDef.Kind.LANDMARK_CAVALRY_SCHOOL:
			if age >= 2:
				out.append(EntityDef.Kind.HORSEMAN)
		_:
			pass
	return out


## 建筑可研究的兵种升级（参考 AOE4：解锁进阶训兵）。空 = 无可升级。
static func building_unit_upgrade(kind: EntityDef.Kind) -> Dictionary:
	match kind:
		EntityDef.Kind.BARRACKS:
			return {
				"unit_kind": EntityDef.Kind.MAN_AT_ARMS,
				"label": "升级·甲胄兵",
				"food_cost": 5,
				"gold_cost": 3,
				"wood_cost": 0,
				"min_age": 2,
			}
		EntityDef.Kind.ARCHERY_RANGE:
			return {
				"unit_kind": EntityDef.Kind.CROSSBOWMAN,
				"label": "升级·弩手",
				"food_cost": 5,
				"gold_cost": 4,
				"wood_cost": 0,
				"min_age": 2,
			}
		_:
			return {}


## 当前建筑可招募兵种（默认解锁 ∪ 已研究升级）。
static func trainable_kinds_for_building(building: BoardEntity, age: int) -> Array[EntityDef.Kind]:
	var out: Array[EntityDef.Kind] = []
	if building == null or building.def == null:
		return out
	var seen: Dictionary = {}
	for unit_kind in default_unlocked_kinds(building.def.kind, age):
		var key := int(unit_kind)
		if seen.has(key):
			continue
		seen[key] = true
		out.append(unit_kind)
	for raw in building.unlocked_kinds:
		var unit_kind := int(raw) as EntityDef.Kind
		var key2 := int(unit_kind)
		if seen.has(key2):
			continue
		## 甲胄兵 / 弩手等仍需封建时代。
		if (
			unit_kind == EntityDef.Kind.MAN_AT_ARMS or unit_kind == EntityDef.Kind.CROSSBOWMAN
		) and age < 2:
			continue
		seen[key2] = true
		out.append(unit_kind)
	return out


## 兼容旧测试：满编模板小队（招募制下仅作参考上限构成，不再自动展开）。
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
	if not is_military_producer(kind):
		return ""
	var unlock := default_unlocked_kinds(kind, age)
	if unlock.is_empty():
		return "自动出兵"
	var names: PackedStringArray = []
	for unit_kind in unlock:
		names.append(def_for_kind(unit_kind).display_name)
	return "自动出兵 %s" % "/".join(names)


static func roster_summary(roster: Array) -> String:
	if roster.is_empty():
		return "花名册空"
	var counts: Dictionary = {}
	var order: Array[EntityDef.Kind] = []
	for raw in roster:
		var unit_kind := int(raw) as EntityDef.Kind
		if not counts.has(unit_kind):
			order.append(unit_kind)
			counts[unit_kind] = 0
		counts[unit_kind] = int(counts[unit_kind]) + 1
	var parts: PackedStringArray = []
	for unit_kind in order:
		parts.append("%s×%d" % [def_for_kind(unit_kind).display_name, int(counts[unit_kind])])
	return "、".join(parts)


## 经济建筑回合产出说明（食物 / 黄金 / 木材独立）。
static func income_summary(def: EntityDef) -> String:
	if def == null:
		return ""
	var parts: PackedStringArray = []
	if def.food_income > 0:
		parts.append("+食%d" % def.food_income)
	if def.gold_income > 0:
		parts.append("+金%d" % def.gold_income)
	if def.wood_income > 0:
		parts.append("+木%d" % def.wood_income)
	if def.population_bonus > 0:
		parts.append("人口上限+%d" % def.population_bonus)
	match def.kind:
		EntityDef.Kind.FARM, EntityDef.Kind.MILL:
			if not parts.is_empty():
				return "农产(×村民) · " + " ".join(parts)
		EntityDef.Kind.GOLD_MINE:
			if not parts.is_empty():
				return "采矿(×村民) · " + " ".join(parts)
		EntityDef.Kind.MARKET, EntityDef.Kind.LANDMARK_CHAMBER:
			if not parts.is_empty():
				return "贸易 · " + " ".join(parts)
		EntityDef.Kind.LUMBER_CAMP:
			if not parts.is_empty():
				return "伐木(×村民) · " + " ".join(parts)
		EntityDef.Kind.HOUSE:
			if not parts.is_empty():
				return "仅人口 · " + " ".join(parts)
		_:
			pass
	return " ".join(parts)


## 军事建筑绑定小队的食物训练成本合计。
static func squad_food_cost(kind: EntityDef.Kind, age: int) -> int:
	var total := 0
	for unit_kind in squad_for_building(kind, age):
		total += def_for_kind(unit_kind).food_cost
	return total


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
	## 建造耗木；产出黄金（个位节拍）。
	def.wood_cost = 5
	def.population_cost = 1
	def.gold_income = 3
	return _with_icon(def)


static func arrow_tower() -> EntityDef:
	var def := _building_base(EntityDef.Kind.ARROW_TOWER, "箭塔", "塔", 22)
	def.attack = 3
	def.attack_range = 3.0
	def.wood_cost = 6
	def.population_cost = 1
	return _with_icon(def)


static func house() -> EntityDef:
	var def := _building_base(EntityDef.Kind.HOUSE, "房屋", "房", 14)
	def.wood_cost = 3
	def.population_cost = 0
	def.population_bonus = 5
	return _with_icon(def)


static func farm() -> EntityDef:
	var def := _building_base(EntityDef.Kind.FARM, "农田", "田", 12)
	def.wood_cost = 3
	def.population_cost = 0
	def.food_income = 2
	return _with_icon(def)


static func mill() -> EntityDef:
	var def := _building_base(EntityDef.Kind.MILL, "磨坊", "磨", 16)
	def.wood_cost = 5
	def.population_cost = 1
	def.food_income = 3
	return _with_icon(def)


static func lumber_camp() -> EntityDef:
	var def := _building_base(EntityDef.Kind.LUMBER_CAMP, "伐木场", "木", 16)
	def.wood_cost = 4
	def.population_cost = 1
	def.wood_income = 4
	return _with_icon(def)


static func barracks() -> EntityDef:
	var def := _building_base(EntityDef.Kind.BARRACKS, "兵营", "兵", 24)
	## 建造耗木；小队训练耗食（放置时另加 squad_food_cost）。
	def.wood_cost = 5
	def.population_cost = 0
	return _with_icon(def)


static func archery_range() -> EntityDef:
	var def := _building_base(EntityDef.Kind.ARCHERY_RANGE, "靶场", "弓营", 22)
	def.wood_cost = 6
	def.population_cost = 0
	return _with_icon(def)


static func stable() -> EntityDef:
	var def := _building_base(EntityDef.Kind.STABLE, "马厩", "厩", 22)
	def.wood_cost = 7
	def.population_cost = 0
	return _with_icon(def)


static func siege_workshop() -> EntityDef:
	var def := _building_base(EntityDef.Kind.SIEGE_WORKSHOP, "攻城器厂", "器", 24)
	def.wood_cost = 8
	def.population_cost = 0
	return _with_icon(def)


static func blacksmith() -> EntityDef:
	var def := _building_base(EntityDef.Kind.BLACKSMITH, "铁匠铺", "铁", 20)
	def.wood_cost = 6
	def.population_cost = 0
	return _with_icon(def)


static func market() -> EntityDef:
	var def := _building_base(EntityDef.Kind.MARKET, "市场", "市", 18)
	def.wood_cost = 5
	def.population_cost = 0
	def.gold_income = 2
	return _with_icon(def)


static func monastery() -> EntityDef:
	var def := _building_base(EntityDef.Kind.MONASTERY, "修道院", "修", 20)
	def.wood_cost = 6
	def.population_cost = 0
	return _with_icon(def)


static func university() -> EntityDef:
	var def := _building_base(EntityDef.Kind.UNIVERSITY, "大学", "学", 20)
	def.wood_cost = 7
	def.population_cost = 0
	return _with_icon(def)


static func keep() -> EntityDef:
	var def := _building_base(EntityDef.Kind.KEEP, "城堡", "堡", 32)
	def.attack = 4
	def.attack_range = 3.5
	def.wood_cost = 9
	def.population_cost = 1
	def.is_structure_target = true
	return _with_icon(def)


static func palisade_wall() -> EntityDef:
	var def := _building_base(EntityDef.Kind.PALISADE_WALL, "木墙", "墙", 30)
	def.wood_cost = 3
	def.population_cost = 0
	def.is_structure_target = true
	return _with_icon(def)


static func palisade_gate() -> EntityDef:
	var def := _building_base(EntityDef.Kind.PALISADE_GATE, "木门", "门", 28)
	def.wood_cost = 4
	def.population_cost = 0
	def.is_structure_target = true
	return _with_icon(def)


static func stone_wall() -> EntityDef:
	var def := _building_base(EntityDef.Kind.STONE_WALL, "石墙", "石墙", 45)
	def.wood_cost = 5
	def.population_cost = 0
	def.is_structure_target = true
	return _with_icon(def)


static func stone_gate() -> EntityDef:
	var def := _building_base(EntityDef.Kind.STONE_GATE, "石门", "石门", 40)
	def.wood_cost = 5
	def.population_cost = 0
	def.is_structure_target = true
	return _with_icon(def)


static func dock() -> EntityDef:
	var def := _building_base(EntityDef.Kind.DOCK, "码头", "码", 20)
	def.wood_cost = 7
	def.population_cost = 0
	## 陆战原型：无海军，仅占格耐久。
	return _with_icon(def)


static func landmark_chamber() -> EntityDef:
	var def := _building_base(EntityDef.Kind.LANDMARK_CHAMBER, "商会厅", "地标", 48)
	def.wood_cost = 9
	def.population_cost = 0
	def.gold_income = 3
	def.is_structure_target = true
	return _with_icon(def)


static func landmark_cavalry_school() -> EntityDef:
	var def := _building_base(EntityDef.Kind.LANDMARK_CAVALRY_SCHOOL, "骑兵学院", "地标", 48)
	def.attack = 2
	def.attack_range = 2.8
	def.wood_cost = 9
	def.population_cost = 0
	def.is_structure_target = true
	return _with_icon(def)


## 军事单位战斗数值对齐 AOE4（aoe4world/data）比例。
## 锚点：黑暗矛兵官方 HP80/攻7/移速1.25 → 盘面 12/3/0.925；射程按棋盘压缩（近战≈0.9，远程≈1.75，原≈3.5 已砍半）。
## 全体可移动单位移速相对原盘面值再统一砍半（玩家与敌军共用 ContentCatalog）。
## 冲车攻城伤官方 200 对 7×12 盘仍偏猛，HP 按比例、攻击压缩，仍靠对建筑双倍。
static func spearman() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.SPEARMAN
	def.display_name = "矛兵"
	def.short_label = "矛"
	## AOE4 French spearman-1：80/7/0.295/1.25；招兵费对齐皇室战争个位 elixir。
	def.max_hp = 12
	def.attack = 3
	def.attack_range = 0.9
	def.move_speed = 0.925
	def.food_cost = 3
	def.population_cost = 1
	return _with_icon(def)


static func archer() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.ARCHER
	def.display_name = "弓箭手"
	def.short_label = "弓"
	## AOE4 French archer-2：70/5/5/1.25 → HP·攻相对矛兵 70/80、5/7；射程棋盘值砍半。
	def.max_hp = 11
	def.attack = 2
	def.attack_range = 1.75
	def.move_speed = 0.925
	def.food_cost = 4
	def.population_cost = 1
	return _with_icon(def)


static func crossbowman() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.CROSSBOWMAN
	def.display_name = "弩手"
	def.short_label = "弩"
	## AOE4 English/Abbasid crossbowman-3：80/11/5/1.125；射程棋盘值砍半。
	def.max_hp = 12
	def.attack = 5
	def.attack_range = 1.75
	def.move_speed = 0.835
	## 高级远程：食 + 金（个位）。
	def.food_cost = 5
	def.gold_cost = 4
	def.population_cost = 1
	return _with_icon(def)


static func man_at_arms() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.MAN_AT_ARMS
	def.display_name = "甲胄兵"
	def.short_label = "甲"
	## AOE4 English man-at-arms-2（封建）：120/10/0.295/1.125
	def.max_hp = 18
	def.attack = 4
	def.attack_range = 0.9
	def.move_speed = 0.835
	## 高级兵：食 + 金（个位）。
	def.food_cost = 5
	def.gold_cost = 3
	def.population_cost = 1
	return _with_icon(def)


static func horseman() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.HORSEMAN
	def.display_name = "骑手"
	def.short_label = "骑"
	## AOE4 French horseman-2：125/9/0.375/1.875
	def.max_hp = 19
	def.attack = 4
	def.attack_range = 1.05
	def.move_speed = 1.39
	## 高级兵：食 + 金（个位）。
	def.food_cost = 6
	def.gold_cost = 4
	def.population_cost = 1
	return _with_icon(def)


static func battering_ram() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.BATTERING_RAM
	def.display_name = "冲车"
	def.short_label = "车"
	## AOE4 French battering-ram-2：410 HP / 0.5375 距 / 0.75 速；攻城伤压缩
	def.max_hp = 62
	def.attack = 8
	def.attack_range = 1.2
	def.move_speed = 0.555
	## 高级兵：食 + 金（个位）。
	def.food_cost = 7
	def.gold_cost = 5
	def.population_cost = 2
	return _with_icon(def)


static func raider() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.RAIDER
	def.display_name = "掠夺者"
	def.short_label = "掠"
	## AOE4 Ayyubids desert-raider-2：120 HP；近战剑 13 / 移速 1.625（棋盘仍作近战）
	def.max_hp = 18
	def.attack = 6
	def.attack_range = 0.9
	def.move_speed = 1.205
	def.population_cost = 0
	return _with_icon(def)


## 敌军专用溅射攻城：投石机（AOE4 mangonel）。仅出现在中后期刷兵混编。
static func mangonel() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.MANGONEL
	def.display_name = "投石机"
	def.short_label = "投"
	## AOE4 mangonel-3：~140 HP / 范围伤；棋盘相对矛兵压缩，主攻 5 + 半径溅射；射程砍半。
	def.max_hp = 28
	def.attack = 5
	def.attack_range = 1.7
	def.splash_radius = 1.15
	def.splash_ratio = 0.7
	def.move_speed = 0.475
	def.population_cost = 0
	return _with_icon(def)


## 敌军专用溅射攻城：一窝蜂（AOE4 nest of bees）。终局混编。
static func nest_of_bees() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.NEST_OF_BEES
	def.display_name = "一窝蜂"
	def.short_label = "蜂"
	## AOE4 nest-of-bees-4：多火箭范围伤；略快、溅射更宽、单发略弱于投石；射程砍半。
	def.max_hp = 24
	def.attack = 4
	def.attack_range = 1.8
	def.splash_radius = 1.35
	def.splash_ratio = 0.55
	def.move_speed = 0.525
	def.population_cost = 0
	return _with_icon(def)


## 村民：不参战；每回合生产 1 名，派往资源建筑工作。
static func villager() -> EntityDef:
	var def := EntityDef.new()
	def.kind = EntityDef.Kind.VILLAGER
	def.display_name = "村民"
	def.short_label = "民"
	## AOE4 French villager-1：50 HP（不参战，攻保持 0）
	def.max_hp = 8
	def.attack = 0
	def.attack_range = 0.0
	def.move_speed = 0.0
	def.food_cost = 0
	def.gold_cost = 0
	def.wood_cost = 0
	def.population_cost = 1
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
