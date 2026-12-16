class_name CombatHitJuice
extends RefCounted
## 自动战打击感（纯表现）：震屏、受击白闪、远程投掷物。
## 不改结算；伤害仍由 AutoCombat 即时写入。


const MELEE_RANGE_MAX := 1.55
const FLASH_DURATION := 0.16
const PROJECTILE_SPEED := 9.5 ## 格/秒
const SHAKE_BASE := 2.8
const SHAKE_PER_DAMAGE := 1.35
const SHAKE_MAX := 14.0
const SHAKE_DURATION := 0.14

## entity_id -> 剩余闪白秒
var flashes: Dictionary = {}
## 飞行中的投掷物：Dictionary{from,to,age,duration,kind}
var projectiles: Array = []
var shake_time: float = 0.0
var shake_amp: float = 0.0
var _shake_seed: int = 1


func clear() -> void:
	flashes.clear()
	projectiles.clear()
	shake_time = 0.0
	shake_amp = 0.0


func has_active() -> bool:
	return not flashes.is_empty() or not projectiles.is_empty() or shake_time > 0.0


func ingest_hits(hits: Array) -> void:
	for raw in hits:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var hit: Dictionary = raw
		var target_id := int(hit.get("target_id", -1))
		var damage := int(hit.get("damage", 1))
		var from: Vector2 = hit.get("from", Vector2.ZERO)
		var to: Vector2 = hit.get("to", Vector2.ZERO)
		var ranged := bool(hit.get("ranged", false))
		var splash := bool(hit.get("splash", false))
		if target_id >= 0:
			flashes[target_id] = FLASH_DURATION
		_bump_shake(damage)
		## 溅射只闪白震屏，不复制投掷物。
		if ranged and not splash:
			var dist := from.distance_to(to)
			var duration := clampf(dist / PROJECTILE_SPEED, 0.08, 0.32)
			projectiles.append({
				"from": from,
				"to": to,
				"age": 0.0,
				"duration": duration,
				"kind": str(hit.get("projectile", "arrow")),
			})


func tick(delta: float) -> void:
	if shake_time > 0.0:
		shake_time = maxf(0.0, shake_time - delta)
		if shake_time <= 0.0:
			shake_amp = 0.0
	var dead_flash: Array[int] = []
	for id in flashes.keys():
		var left: float = float(flashes[id]) - delta
		if left <= 0.0:
			dead_flash.append(int(id))
		else:
			flashes[id] = left
	for id in dead_flash:
		flashes.erase(id)
	var next_projectiles: Array = []
	for p in projectiles:
		var age: float = float(p["age"]) + delta
		if age < float(p["duration"]):
			var copy: Dictionary = p
			copy["age"] = age
			next_projectiles.append(copy)
	projectiles = next_projectiles


func flash_strength(entity_id: int) -> float:
	if not flashes.has(entity_id):
		return 0.0
	return clampf(float(flashes[entity_id]) / FLASH_DURATION, 0.0, 1.0)


func shake_offset() -> Vector2:
	if shake_time <= 0.0 or shake_amp <= 0.0:
		return Vector2.ZERO
	var t := shake_time / SHAKE_DURATION
	_shake_seed = (_shake_seed * 1103515245 + 12345) & 0x7fffffff
	var nx := float((_shake_seed >> 16) & 0xff) / 255.0 * 2.0 - 1.0
	_shake_seed = (_shake_seed * 1103515245 + 12345) & 0x7fffffff
	var ny := float((_shake_seed >> 16) & 0xff) / 255.0 * 2.0 - 1.0
	return Vector2(nx, ny) * shake_amp * t


static func is_ranged_attack(attack_range: float) -> bool:
	return attack_range > MELEE_RANGE_MAX


func _bump_shake(damage: int) -> void:
	var amp := minf(SHAKE_MAX, SHAKE_BASE + float(maxi(damage, 1)) * SHAKE_PER_DAMAGE)
	shake_amp = maxf(shake_amp * 0.55, amp)
	shake_time = SHAKE_DURATION
