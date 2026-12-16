class_name BoardEntity
extends RefCounted
## 棋盘上的运行时实体。部署用格点；自动战用连续世界坐标。


var id: int = 0
var def: EntityDef
var faction: int = 0
var cell: Vector2i = Vector2i.ZERO
## 世界坐标：以格为单位，(0.5,0.5) 为格 (0,0) 中心。
var pos: Vector2 = Vector2.ZERO
var hp: int = 0
var alive: bool = true
var attack_cooldown: float = 0.0
## 军事建筑产兵冷却（秒）；>0 时不可再招，自动/手动共用。
var produce_cooldown: float = 0.0
## 军事建筑花名册（EntityDef.Kind 整型）；同节点续战可按此重建；跨节点开局清空。
var roster: Array = []
## 该建筑已解锁可训兵种（EntityDef.Kind 整型）。
var unlocked_kinds: Array = []
## 资源建筑在岗村民数；产出 = 基础产量 × 在岗数。
var assigned_villagers: int = 0


func setup(p_id: int, p_def: EntityDef, p_faction: int, p_cell: Vector2i) -> void:
	id = p_id
	def = p_def
	faction = p_faction
	cell = p_cell
	pos = MatchState.cell_center(p_cell)
	hp = p_def.max_hp
	alive = true
	attack_cooldown = 0.0
	produce_cooldown = 0.0
	roster.clear()
	unlocked_kinds.clear()
	assigned_villagers = 0


func take_damage(amount: int) -> void:
	if not alive:
		return
	hp = maxi(0, hp - amount)
	if hp <= 0:
		alive = false


func sync_cell_from_pos() -> void:
	cell = MatchState.pos_to_cell(pos)
