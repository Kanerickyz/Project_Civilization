class_name IconCatalog
extends RefCounted
## AoE4 World 公开图标本地路径（见 assets/icons/aoe4/SOURCES.md）。


const DIR := "res://assets/icons/aoe4/"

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
	EntityDef.Kind.MAN_AT_ARMS: DIR + "man_at_arms.png",
	EntityDef.Kind.HORSEMAN: DIR + "horseman.png",
	EntityDef.Kind.BATTERING_RAM: DIR + "battering_ram.png",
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
