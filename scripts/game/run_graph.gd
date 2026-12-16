class_name RunGraph
extends RefCounted
## 一局远征的线性关卡序列（Brotato 式，可复现种子）；无分支选路，难度随关卡序号抬升。


enum NodeType {
	START = 0,
	## 保留枚举位：旧经营节点已废弃，生成器不再产出。
	ECONOMY = 1,
	OUTPOST_BATTLE = 2,
	WAVE_BATTLE = 3,
	FINAL = 4,
}


class NodeData:
	var id: int = 0
	var type: int = NodeType.START
	var title: String = ""
	var col: int = 0
	var row: int = 0
	var outpost_count: int = 1
	## 相对起点深度的难度档（关卡序号越大越难）。
	var difficulty: int = 0
	## 通关关卡发放的三资源奖励（推进时可见）。
	var reward_food: int = 0
	var reward_gold: int = 0
	var reward_wood: int = 0
	var edges: Array[int] = []

	func type_label() -> String:
		match type:
			RunGraph.NodeType.START:
				return "起点"
			RunGraph.NodeType.ECONOMY:
				return "经营"
			RunGraph.NodeType.OUTPOST_BATTLE:
				return "据点战"
			RunGraph.NodeType.WAVE_BATTLE:
				return "波次战"
			RunGraph.NodeType.FINAL:
				return "终局据点"
		return "?"

	func is_battle() -> bool:
		return (
			type == RunGraph.NodeType.OUTPOST_BATTLE
			or type == RunGraph.NodeType.WAVE_BATTLE
			or type == RunGraph.NodeType.FINAL
		)

	func reward_summary() -> String:
		if reward_food <= 0 and reward_gold <= 0 and reward_wood <= 0:
			return ""
		## 紧凑写法，避免竖屏关卡按钮裁切。
		return "+食%d·金%d·木%d" % [reward_food, reward_gold, reward_wood]

	func has_rewards() -> bool:
		return reward_food > 0 or reward_gold > 0 or reward_wood > 0

	## 1-based 战斗关卡序号；起点为 0。
	func stage_number() -> int:
		if type == RunGraph.NodeType.START:
			return 0
		return col


var seed_value: int = 0
var nodes: Array[NodeData] = []
var start_id: int = 0
var final_id: int = 0


func get_node(id: int) -> NodeData:
	for node in nodes:
		if node.id == id:
			return node
	return null


func neighbors_of(id: int) -> Array[int]:
	var node := get_node(id)
	if node == null:
		var empty: Array[int] = []
		return empty
	return node.edges.duplicate()


func max_col() -> int:
	var m := 0
	for node in nodes:
		m = maxi(m, node.col)
	return m


func max_row() -> int:
	var m := 0
	for node in nodes:
		m = maxi(m, node.row)
	return m


## 战斗关卡总数（含终局，不含起点）。
func battle_stage_count() -> int:
	var n := 0
	for node in nodes:
		if node.is_battle():
			n += 1
	return n


static func generate(p_seed: int) -> RunGraph:
	var graph := RunGraph.new()
	graph.seed_value = p_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed as int

	## 线性序列：起点 → 十六场战斗 → 终局（共 18 关深度；无分支）。
	## 深度与旧加长图同量级，难度档仍归一到约 0..8。
	const STAGE_DEPTH := 18
	var last_col := STAGE_DEPTH - 1
	var prev: NodeData = null
	for col in STAGE_DEPTH:
		var type := NodeType.START
		var outposts := 0
		if col == 0:
			type = NodeType.START
		elif col == last_col:
			type = NodeType.FINAL
			outposts = 2
		else:
			type = _pick_linear_type(rng, col, last_col)
			outposts = _outposts_for(type, rng, col, last_col)
		var title := "营地" if type == NodeType.START else _title_for(type, rng)
		if type == NodeType.FINAL:
			title = "要塞终局"
		var node := _make_node(col, type, title, col, 1, outposts)
		## 难度档归一到约 0..8；关卡序号抬升频率/编制（见 AutoCombat）。
		node.difficulty = int(round(float(col) * 8.0 / float(maxi(last_col, 1))))
		_assign_rewards(node, rng)
		graph.nodes.append(node)
		if prev != null:
			_add_edge(prev, node.id)
		prev = node

	_ensure_type_variety(graph.nodes, rng)

	graph.start_id = graph.nodes[0].id
	graph.final_id = graph.nodes[graph.nodes.size() - 1].id
	return graph


static func _ensure_type_variety(nodes: Array[NodeData], rng: RandomNumberGenerator) -> void:
	var has_outpost := false
	var has_wave := false
	var candidates: Array[NodeData] = []
	for node in nodes:
		if node.type == NodeType.START or node.type == NodeType.FINAL:
			continue
		candidates.append(node)
		match node.type:
			NodeType.OUTPOST_BATTLE:
				has_outpost = true
			NodeType.WAVE_BATTLE:
				has_wave = true
	if candidates.is_empty():
		return
	if not has_outpost:
		_retag_node(candidates[rng.randi_range(0, candidates.size() - 1)], NodeType.OUTPOST_BATTLE, rng)
	if not has_wave:
		_retag_node(_pick_retag_target(candidates, NodeType.OUTPOST_BATTLE), NodeType.WAVE_BATTLE, rng)


static func _pick_retag_target(candidates: Array[NodeData], prefer_keep: int) -> NodeData:
	for node in candidates:
		if node.type != prefer_keep and node.type != NodeType.FINAL and node.type != NodeType.START:
			return node
	return candidates[0]


static func _retag_node(node: NodeData, type: int, rng: RandomNumberGenerator) -> void:
	node.type = type
	node.title = _title_for(type, rng)
	node.outpost_count = _outposts_for(type, rng, node.col, 17)
	_assign_rewards(node, rng)


static func _add_edge(from_node: NodeData, to_id: int) -> void:
	if to_id in from_node.edges:
		return
	from_node.edges.append(to_id)


static func _pick_linear_type(rng: RandomNumberGenerator, col: int, last_col: int) -> int:
	## 全部战斗：据点 / 波次；比例随深度略变，保证线性序列可读差异。
	var roll := rng.randf()
	if col == 1:
		return NodeType.WAVE_BATTLE if roll < 0.55 else NodeType.OUTPOST_BATTLE
	if col >= last_col - 1:
		return NodeType.OUTPOST_BATTLE if roll < 0.55 else NodeType.WAVE_BATTLE
	var late_cut := maxi(int(round(float(last_col) * 5.0 / 9.0)), 5)
	var mid_lo := maxi(int(round(float(last_col) * 3.0 / 9.0)), 3)
	var mid_hi := maxi(int(round(float(last_col) * 4.0 / 9.0)), 4)
	if col >= late_cut:
		return NodeType.OUTPOST_BATTLE if roll < 0.5 else NodeType.WAVE_BATTLE
	if col >= mid_lo and col <= mid_hi:
		return NodeType.OUTPOST_BATTLE if roll < 0.48 else NodeType.WAVE_BATTLE
	return NodeType.OUTPOST_BATTLE if rng.randf() < 0.5 else NodeType.WAVE_BATTLE


static func _make_node(
	id: int, type: int, title: String, col: int, row: int, outpost_count: int
) -> NodeData:
	var node := NodeData.new()
	node.id = id
	node.type = type
	node.title = title
	node.col = col
	node.row = row
	node.outpost_count = outpost_count
	return node


static func _outposts_for(
	type: int, rng: RandomNumberGenerator = null, col: int = 1, last_col: int = 8
) -> int:
	match type:
		NodeType.OUTPOST_BATTLE:
			## 中后期更常出现双据点（按相对深度）。
			var progress := float(col) / float(maxi(last_col, 1))
			var twin_chance := 0.25 + progress * 0.48
			if rng != null and rng.randf() < twin_chance:
				return 2
			return 1
		NodeType.FINAL:
			return 2
		_:
			return 0


static func _title_for(type: int, rng: RandomNumberGenerator) -> String:
	match type:
		NodeType.OUTPOST_BATTLE:
			var outp := ["前哨袭扰", "边境据点", "河湾堡垒", "山口哨站", "废墟争夺"]
			return outp[rng.randi_range(0, outp.size() - 1)]
		NodeType.WAVE_BATTLE:
			var wave := ["掠夺波次", "夜袭防线", "伏击山谷", "狼烟警报", "突袭补给线"]
			return wave[rng.randi_range(0, wave.size() - 1)]
		NodeType.FINAL:
			return "要塞终局"
		_:
			return "关卡"


## 按关卡类型与深度生成差异化食/金/木奖励；同种子可复现。
static func _assign_rewards(node: NodeData, rng: RandomNumberGenerator) -> void:
	if node.type == NodeType.START:
		node.reward_food = 0
		node.reward_gold = 0
		node.reward_wood = 0
		return
	## 用归一难度档（约 0..8）加成；奖励与局内个位经济同量级。
	var depth_bonus := maxi(node.difficulty, 0)
	## 0=食重 1=金重 2=木重 3=均衡；终局偏均衡且更高。
	var focus := 3 if node.type == NodeType.FINAL else rng.randi_range(0, 3)
	## 战斗类型略偏：据点偏金木、波次偏食木，保证序列上可见差异。
	if node.type == NodeType.OUTPOST_BATTLE and focus == 0 and rng.randf() < 0.45:
		focus = 1
	if node.type == NodeType.WAVE_BATTLE and focus == 1 and rng.randf() < 0.45:
		focus = 0
	var base := 2 + depth_bonus
	if node.type == NodeType.FINAL:
		base += 2
	match focus:
		0:
			node.reward_food = base + rng.randi_range(2, 4)
			node.reward_gold = rng.randi_range(1, 3)
			node.reward_wood = rng.randi_range(1, 3)
		1:
			node.reward_food = rng.randi_range(1, 3)
			node.reward_gold = base + rng.randi_range(2, 4)
			node.reward_wood = rng.randi_range(1, 3)
		2:
			node.reward_food = rng.randi_range(1, 3)
			node.reward_gold = rng.randi_range(1, 3)
			node.reward_wood = base + rng.randi_range(2, 4)
		_:
			var share := base + rng.randi_range(1, 2)
			node.reward_food = share
			node.reward_gold = share
			node.reward_wood = share
