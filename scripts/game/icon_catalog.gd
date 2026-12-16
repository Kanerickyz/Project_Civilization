class_name IconCatalog
extends RefCounted
## AoE4 World 公开图标本地路径（见 assets/icons/aoe4/SOURCES.md）。


const DIR := "res://assets/icons/aoe4/"

const FOOD := DIR + "food.png"
const GOLD := DIR + "gold.png"
const WOOD := DIR + "wood.png"

const BY_KIND := {
	EntityDef.Kind.TOWN_HALL: DIR + "town_hall.png",
	EntityDef.Kind.OUTPOST: DIR + "outpost.png",
	EntityDef.Kind.GOLD_MINE: DIR + "gold_mine.png",
	EntityDef.Kind.ARROW_TOWER: DIR + "arrow_tower.png",
	EntityDef.Kind.SPEARMAN: DIR + "spearman.png",
	EntityDef.Kind.RAIDER: DIR + "raider.png",
	EntityDef.Kind.ARCHER: DIR + "archer.png",
	EntityDef.Kind.CROSSBOWMAN: DIR + "crossbowman.png",
	EntityDef.Kind.MAN_AT_ARMS: DIR + "man_at_arms.png",
	EntityDef.Kind.HORSEMAN: DIR + "horseman.png",
	EntityDef.Kind.BATTERING_RAM: DIR + "battering_ram.png",
	EntityDef.Kind.MANGONEL: DIR + "mangonel.png",
	EntityDef.Kind.NEST_OF_BEES: DIR + "nest_of_bees.png",
	EntityDef.Kind.HOUSE: DIR + "house.png",
	EntityDef.Kind.FARM: DIR + "farm.png",
	EntityDef.Kind.MILL: DIR + "mill.png",
	EntityDef.Kind.LUMBER_CAMP: DIR + "lumber_camp.png",
	EntityDef.Kind.BARRACKS: DIR + "barracks.png",
	EntityDef.Kind.ARCHERY_RANGE: DIR + "archery_range.png",
	EntityDef.Kind.STABLE: DIR + "stable.png",
	EntityDef.Kind.SIEGE_WORKSHOP: DIR + "siege_workshop.png",
	EntityDef.Kind.BLACKSMITH: DIR + "blacksmith.png",
	EntityDef.Kind.MARKET: DIR + "market.png",
	EntityDef.Kind.MONASTERY: DIR + "monastery.png",
	EntityDef.Kind.UNIVERSITY: DIR + "university.png",
	EntityDef.Kind.KEEP: DIR + "keep.png",
	EntityDef.Kind.PALISADE_WALL: DIR + "palisade_wall.png",
	EntityDef.Kind.PALISADE_GATE: DIR + "palisade_gate.png",
	EntityDef.Kind.STONE_WALL: DIR + "stone_wall.png",
	EntityDef.Kind.STONE_GATE: DIR + "stone_gate.png",
	EntityDef.Kind.DOCK: DIR + "dock.png",
	EntityDef.Kind.LANDMARK_CHAMBER: DIR + "landmark_chamber.png",
	EntityDef.Kind.LANDMARK_CAVALRY_SCHOOL: DIR + "landmark_cavalry_school.png",
	EntityDef.Kind.VILLAGER: DIR + "villager.png",
}


static func path_for_kind(kind: EntityDef.Kind) -> String:
	if BY_KIND.has(kind):
		return str(BY_KIND[kind])
	return ""


static func texture_for_kind(kind: EntityDef.Kind) -> Texture2D:
	var path := path_for_kind(kind)
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


static func texture(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D
