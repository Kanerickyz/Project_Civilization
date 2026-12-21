class_name FlipMatch
extends RefCounted
## 整趟牌局：负责牌的实体身份、结算和局间奖励，不依赖动画或界面。

enum Phase {
	PLAYING,
	SETTLING,
	ROUND_OVER,
	CHOOSING_REWARD,
	SELECTING_CARD,
	LEVEL_OVER,
	SELECTING_FROM_DECK,
	PREVIEWING,
}

class DeckEntry:
	enum State { UNKNOWN, REVEALED, DISCARDED }
	var card: PokerCard
	var state := State.UNKNOWN

var level_index := 0
var target := LevelCatalog.target_for(0)
var round_index := 0
var phase: Phase
var deck := PokerDeck.new()
var rewards: RoundRewards
var slot_cards: Array[PokerCard] = []
var slot_face_up := PackedByteArray()
var flipped_order: Array[int] = []
var round_scores: Array[int] = []
var level_won := false
var tally := BlackjackScore.new()
var marked_card: PokerCard
var pending_reward := RoundRewards.Kind.NONE

var _seed: int
var _layout_rng := RandomNumberGenerator.new()
var _drawn_cards: Array[PokerCard] = []
var _offers: Array[RoundRewards.Kind] = []
var _next_cards: Array[PokerCard] = []


func _init(seed_value: int) -> void:
	_seed = seed_value
	rewards = RoundRewards.new(_seed ^ 0x37f2d5a9)
	_layout_rng.seed = _seed ^ 0x6a951f73
	_reset_level()


func level_score() -> int:
	var total := 0
	for score in round_scores:
		total += score
	return total


func hand_total() -> int:
	return tally.points


func bust_limit() -> int:
	return BlackjackScore.BUST_LIMIT + (RoundRewards.LIMIT_BONUS if rewards.has(RoundRewards.Kind.RAISE_LIMIT) else 0)


func at_bust_limit() -> bool:
	return phase == Phase.PLAYING and hand_total() == bust_limit()


## 界面的自动预览结束后才开放翻牌和排序。
func begin_play() -> bool:
	if phase != Phase.PREVIEWING:
		return false
	phase = Phase.PLAYING
	return true


func can_flip(slot: int) -> bool:
	return phase == Phase.PLAYING and slot >= 0 and slot < slot_cards.size() and slot_face_up[slot] == 0


func can_stand() -> bool:
	return phase == Phase.PLAYING and not flipped_order.is_empty()


func flip(slot: int) -> bool:
	if not can_flip(slot):
		return false
	slot_face_up[slot] = 1
	flipped_order.append(slot)
	tally = BlackjackScore.evaluate(_flipped_cards(), rewards.unlocked(), bust_limit())
	if tally.is_bust():
		_settle_round(0)
	return true


func _flipped_cards() -> Array[PokerCard]:
	var hand: Array[PokerCard] = []
	for i in flipped_order:
		hand.append(slot_cards[i])
	return hand


func sort_hand(kind: RoundRewards.Kind) -> bool:
	if phase != Phase.PLAYING or not rewards.has(kind):
		return false
	if kind != RoundRewards.Kind.SORT_RANK and kind != RoundRewards.Kind.SORT_SUIT:
		return false
	var old_order := slot_cards.duplicate()
	slot_cards.sort_custom(func(a: PokerCard, b: PokerCard) -> bool:
		if kind == RoundRewards.Kind.SORT_SUIT and a.suit != b.suit:
			return _suit_order(a.suit) < _suit_order(b.suit)
		if a.rank != b.rank:
			return a.rank < b.rank
		return old_order.find(a) < old_order.find(b)
	)
	slot_face_up.fill(0)
	for i in flipped_order.size():
		var new_index := slot_cards.find(old_order[flipped_order[i]])
		flipped_order[i] = new_index
		slot_face_up[new_index] = 1
	return true


## 当前手按牌面和原身份排列；即使已经弃牌，也保留本手各实体是否翻开的状态。
func current_hand_snapshot() -> Array[DeckEntry]:
	var entries: Array[DeckEntry] = []
	for card in _cards_by_face(slot_cards):
		var entry := DeckEntry.new()
		if slot_face_up[slot_cards.find(card)] != 0:
			entry.state = DeckEntry.State.REVEALED
		entry.card = card.duplicate_card()
		entries.append(entry)
	return entries


## 按原先的牌库固定顺序展示公开状态，不暴露暗牌所在位置或抽牌顺序。
func deck_snapshot() -> Array[DeckEntry]:
	var entries: Array[DeckEntry] = []
	for card in deck.cards:
		var entry := DeckEntry.new()
		if card in deck.discard_pile:
			entry.state = DeckEntry.State.DISCARDED
		else:
			var slot := slot_cards.find(card)
			if slot >= 0 and slot_face_up[slot]:
				entry.state = DeckEntry.State.REVEALED
		entry.card = card.duplicate_card()
		entries.append(entry)
	return entries


## 冻结后不允许再翻牌或排序；动画结束后才把显示的分数入账。
func lock_stand() -> bool:
	if not can_stand():
		return false
	tally = BlackjackScore.evaluate(_flipped_cards(), rewards.unlocked(), bust_limit(), flipped_order)
	phase = Phase.SETTLING
	return true


func stand() -> bool:
	if phase != Phase.SETTLING:
		return false
	_settle_round(tally.value)
	return true


func has_next_hand() -> bool:
	if phase != Phase.ROUND_OVER:
		return false
	if round_scores.size() < LevelCatalog.ROUNDS_PER_LEVEL:
		return true
	return level_score() >= target and not LevelCatalog.is_final_level(level_index)


func has_next_reward() -> bool:
	return has_next_hand() and not rewards.was_claimed(_reward_node())


func next_level_index() -> int:
	return level_index + int(round_scores.size() == LevelCatalog.ROUNDS_PER_LEVEL)


func next_round_index() -> int:
	return round_scores.size() % LevelCatalog.ROUNDS_PER_LEVEL


func advance_after_round() -> bool:
	if phase != Phase.ROUND_OVER:
		return false
	if not has_next_hand():
		level_won = level_score() >= target
		phase = Phase.LEVEL_OVER
		return true
	_offers = rewards.offers_for(_reward_node(), _has_deck_target(RoundRewards.Kind.ENCHANT),
			deck.can_tear(), _has_deck_target(RoundRewards.Kind.NEIGHBOR_ENCHANT))
	if _offers.is_empty():
		_deal_next()
	else:
		phase = Phase.CHOOSING_REWARD
	return true


func reward_offers() -> Array[RoundRewards.Kind]:
	return _offers.duplicate()


func choose_reward(kind: RoundRewards.Kind) -> bool:
	if phase != Phase.CHOOSING_REWARD or kind not in _offers:
		return false
	if RoundRewards.needs_deck_card(kind):
		pending_reward = kind
		phase = Phase.SELECTING_FROM_DECK
	elif RoundRewards.needs_card(kind):
		_prepare_next_hand()
		pending_reward = kind
		phase = Phase.SELECTING_CARD
	else:
		rewards.claim(_reward_node(), kind)
		_deal_next()
	return true


func preview_cards() -> Array[PokerCard]:
	if phase != Phase.SELECTING_CARD:
		return []
	return _cards_by_face(_next_cards)


func confirm_preview(index: int) -> bool:
	if phase != Phase.SELECTING_CARD or index < 0 or index >= _next_cards.size():
		return false
	var card := _cards_by_face(_next_cards)[index]
	if pending_reward != RoundRewards.Kind.MARK:
		card.convert_to(RoundRewards.CONVERSIONS[pending_reward])
	rewards.claim(_reward_node(), pending_reward)
	_deal_next(card if pending_reward == RoundRewards.Kind.MARK else null)
	return true


func confirm_deck_card(id: int) -> bool:
	if phase != Phase.SELECTING_FROM_DECK:
		return false
	var card := deck.card_by_id(id)
	if card == null or not RoundRewards.has_deck_target(pending_reward, card):
		return false
	match pending_reward:
		RoundRewards.Kind.ENCHANT:
			card.enchanted = true
		RoundRewards.Kind.NEIGHBOR_ENCHANT:
			card.neighbor_enchanted = true
		RoundRewards.Kind.TEAR:
			if not deck.tear(card):
				return false
	rewards.claim(_reward_node(), pending_reward)
	_deal_next()
	return true


func _has_deck_target(kind: RoundRewards.Kind) -> bool:
	return deck.cards.any(func(card: PokerCard) -> bool: return RoundRewards.has_deck_target(kind, card))


func retry_level() -> bool:
	if phase != Phase.LEVEL_OVER or level_won:
		return false
	_reset_level()
	return true


func _reset_level() -> void:
	round_index = 0
	target = LevelCatalog.target_for(level_index)
	round_scores.clear()
	level_won = false
	_setup_deck(level_index)
	_start_hand(deck.draw_many(LevelCatalog.GRID_SIZE))


func _setup_deck(index: int) -> void:
	deck.setup(_seed ^ (index * 9973))


func _reward_node() -> int:
	return level_index * LevelCatalog.ROUNDS_PER_LEVEL + round_index


func _settle_round(score: int) -> void:
	phase = Phase.ROUND_OVER
	round_scores.append(score)
	# 保留抽牌顺序，避免桌面洗位或玩家排序改变日后牌库回洗的输入。
	deck.discard_many(_drawn_cards)


func _prepare_next_hand() -> void:
	# 牌库操作优先于切关重洗和抽牌；预览的九张不会再抽第二次。
	if next_level_index() != level_index:
		_setup_deck(next_level_index())
	_next_cards = deck.draw_many(LevelCatalog.GRID_SIZE)


func _deal_next(marked: PokerCard = null) -> void:
	if _next_cards.is_empty():
		_prepare_next_hand()
	var level := next_level_index()
	round_index = next_round_index()
	if level != level_index:
		level_index = level
		target = LevelCatalog.target_for(level)
		round_scores.clear()
	_start_hand(_next_cards, marked)
	_next_cards = []


func _start_hand(cards: Array[PokerCard], marked: PokerCard = null) -> void:
	_drawn_cards = cards
	slot_cards = cards.duplicate()
	for i in range(slot_cards.size() - 1, 0, -1):
		var other := _layout_rng.randi_range(0, i)
		var card := slot_cards[i]
		slot_cards[i] = slot_cards[other]
		slot_cards[other] = card
	slot_face_up.resize(slot_cards.size())
	slot_face_up.fill(0)
	flipped_order.clear()
	_offers.clear()
	pending_reward = RoundRewards.Kind.NONE
	marked_card = marked
	tally = BlackjackScore.evaluate([], [], bust_limit())
	phase = Phase.PREVIEWING


static func _cards_by_face(cards: Array[PokerCard]) -> Array[PokerCard]:
	var ordered := cards.duplicate()
	ordered.sort_custom(func(a: PokerCard, b: PokerCard) -> bool:
		if a.rank != b.rank:
			return a.rank < b.rank
		if a.suit != b.suit:
			return _suit_order(a.suit) < _suit_order(b.suit)
		return a.identity() < b.identity()
	)
	return ordered


static func _suit_order(suit: PokerCard.Suit) -> int:
	return [PokerCard.Suit.SPADES, PokerCard.Suit.HEARTS, PokerCard.Suit.CLUBS, PokerCard.Suit.DIAMONDS].find(suit)
