class_name BoardEntity
extends RefCounted
## 棋盘上的运行时实体。


var id: int = 0
var def: EntityDef
var faction: int = 0
var cell: Vector2i = Vector2i.ZERO
var hp: int = 0
var alive: bool = true


func setup(p_id: int, p_def: EntityDef, p_faction: int, p_cell: Vector2i) -> void:
	id = p_id
	def = p_def
	faction = p_faction
	cell = p_cell
	hp = p_def.max_hp
	alive = true


func take_damage(amount: int) -> void:
	if not alive:
		return
	hp = maxi(0, hp - amount)
	if hp <= 0:
		alive = false
