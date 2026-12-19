class_name FlipMatch
extends RefCounted
## 单关：只记录实际押上桌的筹码。救场费和转换消耗不进入押注账。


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
	BETTING,
}

class DeckEntry:
	enum State { UNKNOWN, REVEALED, DISCARDED }
	var card: PokerCard
	var state := State.UNKNOWN

var chips: ChipRack
var level_index: int = 0
var target: int = LevelCatalog.target_for(0)
var round_index: int = 0 ## 0..2 当前轮
var phase: Phase = Phase.BETTING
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
var pending_conversion := -1
var _before_conversion: Dictionary[PokerCard, PokerCard] = {}
var _busted_stakes: Array[int] = [] ## 待决定是否救场的这一手
var _retry_stakes: Array[int] = [] ## 本关放弃或无法救场的押注
var _retry_claimed := false


func start_level(p_level_index: int, seed_value: int = -1, rack: ChipRack = null, run_deck: PokerDeck = null) -> void:
	chips = rack if rack != null else ChipRack.new()
	level_index = clampi(p_level_index, 0, LevelCatalog.LEVEL_COUNT - 1)
	target = LevelCatalog.target_for(level_index)
	round_index = 0
	round_scores.clear()
	level_won = false
	_retry_stakes.clear()
	_retry_claimed = false
	reward = 0
	deck = run_deck if run_deck != null else PokerDeck.new()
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


func at_bust_limit() -> bool:
	return phase == Phase.PLAYING and hand_total() == BlackjackScore.BUST_LIMIT


func hand_score() -> int:
	return tally.value


func can_stake(kind: int) -> bool:
	if phase != Phase.BETTING or pending_conversion >= 0 or chips == null:
		return false
	return chips.count(kind) > 0


func has_wagered() -> bool:
	return not stakes.is_empty() or not _before_conversion.is_empty()


func stake(kind: int) -> bool:
	if not can_stake(kind):
		return false
	if kind in ChipRack.CONVERSIONS:
		pending_conversion = kind
	else:
		chips.take(kind)
		stakes.append(kind)
	state_changed.emit()
	return true


func convert_slot(slot: int) -> bool:
	if phase != Phase.BETTING or pending_conversion < 0 or slot < 0 or slot >= slot_cards.size():
		return false
	if not chips.take(pending_conversion):
		return false
	var card := slot_cards[slot]
	if not _before_conversion.has(card):
		_before_conversion[card] = card.duplicate_card()
	card.convert_to(ChipRack.CONVERSIONS.find(pending_conversion) as PokerCard.Suit)
	pending_conversion = -1
	state_changed.emit()
	return true


func start_flipping() -> bool:
	if phase != Phase.BETTING or pending_conversion >= 0 or slot_cards.is_empty():
		return false
	phase = Phase.PLAYING
	state_changed.emit()
	return true


## 顺序固定，不区分未抽牌与桌上盖牌。暗改在翻开或弃置前仍显示原花色，避免对照反查点数。
func deck_snapshot() -> Array[DeckEntry]:
	var entries: Array[DeckEntry] = []
	var revealed := _hand()
	for card in deck.cards:
		var entry := DeckEntry.new()
		if card in deck.discard_pile:
			entry.state = DeckEntry.State.DISCARDED
		elif card in revealed:
			entry.state = DeckEntry.State.REVEALED
		var shown: PokerCard = _before_conversion.get(card, card) if entry.state == DeckEntry.State.UNKNOWN else card
		entry.card = shown.duplicate_card()
		entries.append(entry)
	return entries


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
		_busted_stakes.append_array(stakes)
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
	# 先扣未押的通用筹码，不能拿本手押注垫付救场费。
	_refund(_busted_stakes)
	deck.discard_many(slot_cards)
	_start_round()
	state_changed.emit()
	return true


func forfeit_round() -> bool:
	if phase != Phase.BUST_CHOICE:
		return false
	_retry_stakes.append_array(_busted_stakes)
	_busted_stakes.clear()
	_settle_round(0)
	return true


func retry_refund_count() -> int:
	return _retry_stakes.size()


func claim_retry() -> bool:
	if phase != Phase.LEVEL_OVER or level_won or _retry_claimed:
		return false
	_retry_claimed = true
	_refund(_retry_stakes)
	return true


func _refund(batch: Array[int]) -> void:
	for kind in batch:
		chips.return_chip(kind)
	batch.clear()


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
	phase = Phase.BETTING
	_before_conversion.clear()
	pending_conversion = -1
	stakes.clear()
	_busted_stakes.clear()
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
	_refund(stakes)
	round_scores.append(score)
	deck.discard_many(slot_cards)
	round_settled.emit(score, level_score())
	state_changed.emit()


func _finish_level() -> void:
	phase = Phase.LEVEL_OVER
	level_won = level_score() >= target
	if level_won:
		_retry_stakes.clear()
		if chips.reward_win(level_index):
			reward = ChipRack.LEVEL_REWARD
	level_finished.emit(level_won, level_score(), target)
	state_changed.emit()
