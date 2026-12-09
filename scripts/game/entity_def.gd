class_name EntityDef
extends Resource
## 单位 / 建筑 / 据点的静态数值定义。


enum Kind {
	TOWN_HALL,
	OUTPOST,
	GOLD_MINE,
	ARROW_TOWER,
	SPEARMAN,
	RAIDER,
	ARCHER,
	MAN_AT_ARMS,
	HORSEMAN,
	BATTERING_RAM,
	## —— AOE4 建筑扩展（追加在末尾，保持旧 kind 整数值）——
	HOUSE,
	FARM,
	MILL,
	LUMBER_CAMP,
	BARRACKS,
	ARCHERY_RANGE,
	STABLE,
	SIEGE_WORKSHOP,
	BLACKSMITH,
	MARKET,
	MONASTERY,
	UNIVERSITY,
	KEEP,
	PALISADE_WALL,
	PALISADE_GATE,
	STONE_WALL,
	STONE_GATE,
	DOCK,
	LANDMARK_CHAMBER,
	LANDMARK_CAVALRY_SCHOOL,
	## —— 经营扩展（追加在末尾，保持旧 kind 整数值）——
	VILLAGER,
	## —— 靶场进阶远程（追加在末尾）——
	CROSSBOWMAN,
}

@export var kind: Kind = Kind.SPEARMAN
@export var display_name: String = ""
@export var max_hp: int = 10
@export var attack: int = 1
## 攻击距离（格为单位，连续空间）。
@export var attack_range: float = 1.0
## 移动速度（格/秒）；建筑为 0。
@export var move_speed: float = 0.0
@export var gold_cost: int = 0
@export var wood_cost: int = 0
## 军事建筑/单位训练消耗食物。
@export var food_cost: int = 0
@export var population_cost: int = 1
@export var gold_income: int = 0
@export var wood_income: int = 0
@export var food_income: int = 0
## 房屋等：提高人口上限。
@export var population_bonus: int = 0
@export var is_building: bool = false
@export var is_structure_target: bool = false
@export var short_label: String = "?"
@export var icon_path: String = ""
