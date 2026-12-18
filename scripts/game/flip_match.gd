class_name FlipMatch
extends RefCounted
## 单关：翻牌前押注，停牌退还；爆牌先没收，再由未押通用筹码救场。


signal state_changed
signal card_flipped(slot_index: int, card: PokerCard, hand_total: int)
signal round_busted(hand_total: int)
signal round_settled(round_score: int, level_score: int)
signal level_finished(won: bool, level_score: int, target: int)


enum Phase {
	PLAYING,
	ROUND_OVER,
	LEVEL_OVER,
	BUST_CHOICE,
}

var chips: ChipRack
var level_index: int = 0
var target: int = LevelCatalog.target_for(0)
var round_index: int = 0 ## 0..2 当前轮
var phase: Phase = Phase.PLAYING
var deck: PokerDeck = PokerDeck.new()
var slot_cards: Array[PokerCard] = [] ## 本轮 9 张
var slot_face_up: PackedByteArray = PackedByteArray() ## 0/1
var flipped_order: Array[int] = [] ## 翻开顺序（slot 下标）
var round_scores: Array[int] = [] ## 已结算轮得分
var level_won: bool = false
var stakes: Array[int] = []
var tally := BlackjackScore.new()
var lost_count := 0
var returned_count := 0
var reward := 0


func start_level(p_level_index: int, seed_value: int = -1, rack: ChipRack = null) -> void:
	chips = rack if rack != null else ChipRack.new()
	level_index = clampi(p_level_index, 0, LevelCatalog.LEVEL_COUNT - 1)
	target = LevelCatalog.target_for(level_index)
	round_index = 0
	round_scores.clear()
	level_won = false
	reward = 0
	deck.setup(seed_value)
	_start_round()
	state_changed.emit()


func level_score() -> int:
	var sum := 0
	for s in round_scores:
		sum += s
	return sum


func _hand() -> Array[PokerCard]:
	var cards: Array[PokerCard] = []
	for slot_i in flipped_order:
		cards.append(slot_cards[slot_i])
	return cards


func hand_total() -> int:
	return tally.points


func hand_score() -> int:
	return tally.value


func can_stake(kind: int) -> bool:
	if phase != Phase.PLAYING or not flipped_order.is_empty() or chips == null:
		return false
	return chips.count(kind) > 0


func stake(kind: int) -> bool:
	if not can_stake(kind) or not chips.take(kind):
		return false
	stakes.append(kind)
	state_changed.emit()
	return true


func flipped_count() -> int:
	return flipped_order.size()


func can_flip(slot_index: int) -> bool:
	if phase != Phase.PLAYING:
		return false
	if slot_index < 0 or slot_index >= slot_cards.size():
		return false
	return slot_face_up[slot_index] == 0


func can_stand() -> bool:
	return phase == Phase.PLAYING and flipped_order.size() > 0


func flip(slot_index: int) -> bool:
	if not can_flip(slot_index):
		return false
	slot_face_up[slot_index] = 1
	flipped_order.append(slot_index)
	# 先保留本手逐枚明细；爆牌后桌上筹码立即清空，动画只读明细。
	tally = BlackjackScore.evaluate(_hand(), stakes)
	var total := hand_total()
	var busted := BlackjackScore.is_bust(total)
	if busted:
		phase = Phase.BUST_CHOICE
		lost_count = stakes.size()
		stakes.clear()
	card_flipped.emit(slot_index, slot_cards[slot_index], total)
	if busted:
		round_busted.emit(total)
		if not chips.can_rescue():
			forfeit_round()
			return true
	state_changed.emit()
	return true


func rescue_round(kind: int) -> bool:
	if phase != Phase.BUST_CHOICE or kind != ChipRack.Kind.COMMON or not chips.spend_rescue():
		return false
	deck.discard_many(slot_cards)
	_start_round()
	state_changed.emit()
	return true


func forfeit_round() -> bool:
	if phase != Phase.BUST_CHOICE:
		return false
	_settle_round(0)
	return true


func stand() -> bool:
	if not can_stand():
		return false
	_settle_round(hand_score())
	return true


## 结算动画结束后由 UI 调用：进入下一轮或判定通关。
func advance_after_round() -> void:
	if phase != Phase.ROUND_OVER:
		return
	if round_scores.size() >= LevelCatalog.ROUNDS_PER_LEVEL:
		_finish_level()
		return
	round_index = round_scores.size()
	_start_round()
	state_changed.emit()


func _start_round() -> void:
	phase = Phase.PLAYING
	stakes.clear()
	tally = BlackjackScore.new()
	lost_count = 0
	returned_count = 0
	round_index = round_scores.size()
	slot_cards = deck.draw_many(LevelCatalog.GRID_SIZE)
	# 第六次发牌时由 PokerDeck.ensure_draw 将弃牌洗回，始终只有一副牌。
	slot_face_up = PackedByteArray()
	slot_face_up.resize(LevelCatalog.GRID_SIZE)
	for i in LevelCatalog.GRID_SIZE:
		slot_face_up[i] = 0
	flipped_order.clear()


func _settle_round(score: int) -> void:
	phase = Phase.ROUND_OVER
	returned_count = stakes.size()
	for kind in stakes:
		chips.return_chip(kind)
	stakes.clear()
	round_scores.append(score)
	deck.discard_many(slot_cards)
	round_settled.emit(score, level_score())
	state_changed.emit()


func _finish_level() -> void:
	phase = Phase.LEVEL_OVER
	level_won = level_score() >= target
	if level_won and chips.reward_win(level_index):
		reward = ChipRack.LEVEL_REWARD
	level_finished.emit(level_won, level_score(), target)
	state_changed.emit()
