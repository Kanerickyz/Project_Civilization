class_name BlackjackScore
extends RefCounted
## 一次翻牌的计分明细。停牌后才由界面按阶段揭示。

const BUST_LIMIT := 21
## 单牌加成和最多六个整轮十分位乘数，均精确保存到入账。
const SCORE_SCALE := 10_000_000
const UNITS_PER_TENTH := 1_000_000
const NEIGHBOR_BONUS_TENTHS := 2

class MultiplierStep:
	var kind: RoundRewards.Kind
	var tenths: int
	var before_units: int
	var after_units: int

var points := 0 ## 有符号爆牌点，由满点和爆牌条件使用。
var face_points := 0 ## 同一组实际牌点的正值之和，不含加成。
var limit := BUST_LIMIT
var card_count := 0
var card_points: Array[int] = []
var card_bonuses: Array[int] = [] ## 与 card_points 同序，每张牌的加分（十分位整数）。
var bonus_tenths := 0
var base_score_units := 0
var score_units := 0
var value := 0
var steps: Array[MultiplierStep] = []


func is_bust() -> bool:
	return points > limit


static func display_units(units: int) -> String:
	if units % SCORE_SCALE == 0:
		@warning_ignore("integer_division")
		return str(units / SCORE_SCALE)
	return String.num(float(units) / SCORE_SCALE, 7)


static func display_tenths(tenths: int) -> String:
	if tenths % 10 == 0:
		@warning_ignore("integer_division")
		return str(tenths / 10)
	return String.num(float(tenths) / 10.0, 1)


func card_total_tenths() -> int:
	return face_points * 10 + bonus_tenths


## slots 与 cards 同序；只有停牌计分才传入最终位置，翻牌风险检查不传。
static func evaluate(cards: Array[PokerCard], effects: Array[RoundRewards.Kind] = [],
		bust_limit: int = BUST_LIMIT, slots: Array[int] = []) -> BlackjackScore:
	var result := BlackjackScore.new()
	result.limit = bust_limit
	result.card_count = cards.size()
	result.card_bonuses.resize(cards.size())
	result.card_bonuses.fill(0)
	if cards.is_empty():
		return result
	var ranks: Dictionary[int, int] = {}
	var single_suit := cards.size() >= 2
	for card in cards:
		var hard := card.hard_points()
		result.card_points.append(hard)
		result.points += -hard if card.enchanted else hard
		ranks[card.rank] = ranks.get(card.rank, 0) + 1
		single_suit = single_suit and card.suit == cards[0].suit
	# 附魔 A 取 11 会降低爆牌点，先处理它，再沿用普通 A 的软牌规则。
	for i in cards.size():
		if cards[i].rank == 1 and cards[i].enchanted:
			result.card_points[i] = 11
			result.points -= 10
	for i in cards.size():
		if cards[i].rank == 1 and not cards[i].enchanted and result.points + 10 <= result.limit:
			result.card_points[i] = 11
			result.points += 10
	for point in result.card_points:
		result.face_points += point
	if result.is_bust():
		return result
	if slots.size() == cards.size():
		for i in cards.size():
			if cards[i].neighbor_enchanted and _has_revealed_neighbor(slots[i], slots):
				var bonus := result.card_points[i] * NEIGHBOR_BONUS_TENTHS
				result.card_bonuses[i] = bonus
				result.bonus_tenths += bonus

	var pairs := 0
	var trips := false
	for count: int in ranks.values():
		pairs += int(count == 2)
		trips = trips or count == 3
	var matches := {
		RoundRewards.Kind.EXACT: result.points == result.limit,
		RoundRewards.Kind.FLUSH: single_suit,
		RoundRewards.Kind.PAIR: pairs >= 1,
		RoundRewards.Kind.TWO_PAIR: pairs >= 2,
		RoundRewards.Kind.STRAIGHT: _has_straight(ranks),
		RoundRewards.Kind.TRIPS: trips,
	}
	result.base_score_units = result.card_total_tenths() * result.card_count * UNITS_PER_TENTH
	result.score_units = result.base_score_units
	for kind: RoundRewards.Kind in RoundRewards.MULTIPLIERS:
		if kind not in effects or not matches[kind]:
			continue
		var step := MultiplierStep.new()
		step.kind = kind
		step.tenths = RoundRewards.MULTIPLIERS[kind]
		step.before_units = result.score_units
		@warning_ignore("integer_division")
		result.score_units = result.score_units * step.tenths / 10
		step.after_units = result.score_units
		result.steps.append(step)
	# 正分去尾取整；乘法步骤只显示精确小计，不逐步取整。
	@warning_ignore("integer_division")
	result.value = result.score_units / SCORE_SCALE
	return result


static func _has_revealed_neighbor(slot: int, slots: Array[int]) -> bool:
	const COLUMNS := LevelCatalog.GRID_COLUMNS
	var column := slot % COLUMNS
	return ((column > 0 and slot - 1 in slots) or (column < COLUMNS - 1 and slot + 1 in slots)
			or slot - COLUMNS in slots or slot + COLUMNS in slots)


static func _has_straight(ranks: Dictionary[int, int]) -> bool:
	var run_length := 0
	for rank in range(1, 15):
		var face := 1 if rank == 14 else rank
		run_length = run_length + 1 if ranks.has(face) else 0
		if run_length >= 3:
			return true
	return false
