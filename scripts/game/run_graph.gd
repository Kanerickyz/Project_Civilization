class_name RunGraph
extends RefCounted
## 一局远征的随机小节点图（可复现种子）。


enum NodeType {
	START = 0,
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


static func generate(p_seed: int) -> RunGraph:
	var graph := RunGraph.new()
	graph.seed_value = p_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed as int

	var start := _make_node(0, NodeType.START, "营地", 0, 1, 0)
	var left_type := _pick_branch_type(rng)
	var right_type := _pick_branch_type(rng)
	if left_type == right_type:
		right_type = NodeType.ECONOMY if left_type != NodeType.ECONOMY else NodeType.WAVE_BATTLE
	var left := _make_node(1, left_type, _title_for(left_type, rng), 1, 0, _outposts_for(left_type))
	var right := _make_node(2, right_type, _title_for(right_type, rng), 1, 2, _outposts_for(right_type))
	var mid_type := NodeType.OUTPOST_BATTLE if rng.randf() < 0.55 else NodeType.WAVE_BATTLE
	var mid := _make_node(3, mid_type, _title_for(mid_type, rng), 2, 1, _outposts_for(mid_type))
	var final := _make_node(4, NodeType.FINAL, "要塞终局", 3, 1, 2)

	start.edges = [1, 2] as Array[int]
	left.edges = [3] as Array[int]
	right.edges = [3] as Array[int]
	mid.edges = [4] as Array[int]
	final.edges = [] as Array[int]

	graph.nodes = [start, left, right, mid, final]
	graph.start_id = 0
	graph.final_id = 4
	return graph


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
	var roll := rng.randf()
	if roll < 0.34:
		return NodeType.ECONOMY
	if roll < 0.67:
		return NodeType.OUTPOST_BATTLE
	return NodeType.WAVE_BATTLE


static func _outposts_for(type: int) -> int:
	match type:
		NodeType.OUTPOST_BATTLE:
			return 1
		NodeType.FINAL:
			return 2
		_:
			return 0


static func _title_for(type: int, rng: RandomNumberGenerator) -> String:
	match type:
		NodeType.ECONOMY:
			return "补给营地" if rng.randf() < 0.5 else "市集"
		NodeType.OUTPOST_BATTLE:
			return "前哨袭扰" if rng.randf() < 0.5 else "边境据点"
		NodeType.WAVE_BATTLE:
			return "掠夺波次" if rng.randf() < 0.5 else "夜袭防线"
		NodeType.FINAL:
			return "要塞终局"
		_:
			return "节点"
