class_name RunGraph
extends RefCounted
## 一局远征的随机节点图（可复现种子）；全部战斗节点，通关奖励差异化。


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
	## 相对起点深度的难度档（col 越大越难）。
	var difficulty: int = 0
	## 通关节点发放的三资源奖励（选路时可见）。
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
		## 紧凑写法，避免竖屏节点按钮裁切。
		return "+食%d·金%d·木%d" % [reward_food, reward_gold, reward_wood]

	func has_rewards() -> bool:
		return reward_food > 0 or reward_gold > 0 or reward_wood > 0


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


static func generate(p_seed: int) -> RunGraph:
	var graph := RunGraph.new()
	graph.seed_value = p_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed as int

	## 深度 0..17：起点 → 十六层分支 → 终局（约 32～44 节点；相对 PC-133 层数/规模 ×2）。
	var layer_widths: Array[int] = [
		1, 2, 3, 2, 3, 2, 3, 2, 3, 2, 3, 2, 3, 2, 3, 2, 2, 1
	]
	if rng.randf() < 0.4:
		layer_widths[1] = 3
	if rng.randf() < 0.45:
		layer_widths[2] = 2
	if rng.randf() < 0.4:
		layer_widths[3] = 3
	if rng.randf() < 0.35:
		layer_widths[5] = 3
	if rng.randf() < 0.4:
		layer_widths[6] = 2
	if rng.randf() < 0.35:
		layer_widths[8] = 2
	if rng.randf() < 0.4:
		layer_widths[9] = 3
	if rng.randf() < 0.35:
		layer_widths[11] = 3
	if rng.randf() < 0.4:
		layer_widths[12] = 2
	if rng.randf() < 0.35:
		layer_widths[14] = 2

	var layers: Array = [] # Array[Array[NodeData]]
	var next_id := 0
	var last_col := layer_widths.size() - 1
	for col in layer_widths.size():
		var width: int = layer_widths[col]
		var layer: Array[NodeData] = []
		for i in width:
			var row := _row_for_slot(i, width)
			var type := NodeType.START
			var outposts := 0
			if col == 0:
				type = NodeType.START
			elif col == last_col:
				type = NodeType.FINAL
				outposts = 2
			else:
				type = _pick_layer_type(rng, col, i, width, last_col)
				outposts = _outposts_for(type, rng, col, last_col)
			var title := "营地" if type == NodeType.START else _title_for(type, rng)
			if type == NodeType.FINAL:
				title = "要塞终局"
			var node := _make_node(next_id, type, title, col, row, outposts)
			## 难度档归一到约 0..8，与 PC-133 曲线同量级，避免加长后中段就顶满敌军上限。
			node.difficulty = int(round(float(col) * 8.0 / float(maxi(last_col, 1))))
			_assign_rewards(node, rng)
			next_id += 1
			layer.append(node)
			graph.nodes.append(node)
		layers.append(layer)

	_ensure_type_variety(layers, rng)

	## 层间连边：保证下一层每个节点至少一条入边，且当前层每个节点至少一条出边。
	for col in layers.size() - 1:
		var cur: Array = layers[col]
		var nxt: Array = layers[col + 1]
		for node in cur:
			node.edges = [] as Array[int]
		var incoming: Dictionary = {} # next_id -> true
		for i in cur.size():
			var from_node: NodeData = cur[i]
			var primary: NodeData = nxt[clampi(int(round(float(i) * float(nxt.size() - 1) / float(maxi(cur.size() - 1, 1)))), 0, nxt.size() - 1)]
			_add_edge(from_node, primary.id)
			incoming[primary.id] = true
			if nxt.size() > 1 and rng.randf() < 0.55:
				var alt: NodeData = nxt[rng.randi_range(0, nxt.size() - 1)]
				_add_edge(from_node, alt.id)
				incoming[alt.id] = true
		for j in nxt.size():
			var to_node: NodeData = nxt[j]
			if incoming.has(to_node.id):
				continue
			var donor: NodeData = cur[clampi(int(round(float(j) * float(cur.size() - 1) / float(maxi(nxt.size() - 1, 1)))), 0, cur.size() - 1)]
			_add_edge(donor, to_node.id)

	graph.start_id = (layers[0][0] as NodeData).id
	graph.final_id = (layers[layers.size() - 1][0] as NodeData).id
	return graph


static func _ensure_type_variety(layers: Array, rng: RandomNumberGenerator) -> void:
	var has_outpost := false
	var has_wave := false
	var candidates: Array[NodeData] = []
	for col in range(1, layers.size() - 1):
		for node in layers[col]:
			var n: NodeData = node
			candidates.append(n)
			match n.type:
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
	## last_col 默认按加长图深度，避免翻倍后中后段 twin 概率偏弱。
	node.outpost_count = _outposts_for(type, rng, node.col, 17)
	_assign_rewards(node, rng)


static func _add_edge(from_node: NodeData, to_id: int) -> void:
	if to_id in from_node.edges:
		return
	from_node.edges.append(to_id)


static func _row_for_slot(slot: int, width: int) -> int:
	if width <= 1:
		return 1
	if width == 2:
		return 0 if slot == 0 else 2
	## width 3 → rows 0,1,2
	return slot


static func _pick_layer_type(
	rng: RandomNumberGenerator, col: int, slot: int, width: int, last_col: int
) -> int:
	## 全部战斗：据点 / 波次；阈值按 last_col 缩放，适配加长图。
	var roll := rng.randf()
	if col == 1:
		if slot == 0:
			return NodeType.WAVE_BATTLE if roll < 0.55 else NodeType.OUTPOST_BATTLE
		if slot == width - 1:
			return NodeType.OUTPOST_BATTLE if roll < 0.6 else NodeType.WAVE_BATTLE
		return _pick_branch_type(rng)
	## 倒数第二层仍混合两种战斗。
	if col >= last_col - 1:
		return NodeType.OUTPOST_BATTLE if roll < 0.55 else NodeType.WAVE_BATTLE
	var late_cut := maxi(int(round(float(last_col) * 5.0 / 9.0)), 5)
	var mid_lo := maxi(int(round(float(last_col) * 3.0 / 9.0)), 3)
	var mid_hi := maxi(int(round(float(last_col) * 4.0 / 9.0)), 4)
	if col >= late_cut:
		return NodeType.OUTPOST_BATTLE if roll < 0.5 else NodeType.WAVE_BATTLE
	if col >= mid_lo and col <= mid_hi:
		return NodeType.OUTPOST_BATTLE if roll < 0.48 else NodeType.WAVE_BATTLE
	return _pick_branch_type(rng)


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


static func _pick_branch_type(rng: RandomNumberGenerator) -> int:
	return NodeType.OUTPOST_BATTLE if rng.randf() < 0.5 else NodeType.WAVE_BATTLE


static func _outposts_for(
	type: int, rng: RandomNumberGenerator = null, col: int = 1, last_col: int = 8
) -> int:
	match type:
		NodeType.OUTPOST_BATTLE:
			## 中后期更常出现双据点（按相对深度，避免加长图后过早锁死双据点）。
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
			return "节点"


## 按节点类型与深度生成差异化食/金/木奖励；同种子可复现。
static func _assign_rewards(node: NodeData, rng: RandomNumberGenerator) -> void:
	if node.type == NodeType.START:
		node.reward_food = 0
		node.reward_gold = 0
		node.reward_wood = 0
		return
	## 用归一难度档（约 0..8）加成，避免加长图后深度直接放大奖励。
	var depth_bonus := maxi(node.difficulty, 0) * 3
	## 0=食重 1=金重 2=木重 3=均衡；终局偏均衡且更高。
	var focus := 3 if node.type == NodeType.FINAL else rng.randi_range(0, 3)
	## 战斗类型略偏：据点偏金木、波次偏食木，保证图上可见差异。
	if node.type == NodeType.OUTPOST_BATTLE and focus == 0 and rng.randf() < 0.45:
		focus = 1
	if node.type == NodeType.WAVE_BATTLE and focus == 1 and rng.randf() < 0.45:
		focus = 0
	var base := 18 + depth_bonus
	if node.type == NodeType.FINAL:
		base += 20
	match focus:
		0:
			node.reward_food = base + rng.randi_range(16, 28)
			node.reward_gold = rng.randi_range(4, 12)
			node.reward_wood = rng.randi_range(4, 12)
		1:
			node.reward_food = rng.randi_range(4, 12)
			node.reward_gold = base + rng.randi_range(16, 28)
			node.reward_wood = rng.randi_range(4, 12)
		2:
			node.reward_food = rng.randi_range(4, 12)
			node.reward_gold = rng.randi_range(4, 12)
			node.reward_wood = base + rng.randi_range(16, 28)
		_:
			var share := base + rng.randi_range(6, 14)
			node.reward_food = share
			node.reward_gold = share
			node.reward_wood = share
