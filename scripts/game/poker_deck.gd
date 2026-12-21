class_name PokerDeck
extends RefCounted
## 初始黑桃、红桃各 A–K 共 26 张；不够时将弃牌洗回，撕毁的实体不会返回。


var cards: Array[PokerCard] = []
var draw_pile: Array[PokerCard] = []
var discard_pile: Array[PokerCard] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(seed_value: int = -1) -> void:
	if seed_value < 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value
	if cards.is_empty():
		for suit: PokerCard.Suit in PokerCard.Suit.values():
			for rank in range(1, PokerCard.RANKS_PER_SUIT + 1):
				cards.append(PokerCard.new(suit, rank))
	draw_pile = cards.duplicate()
	discard_pile.clear()
	shuffle_draw()


func shuffle_draw() -> void:
	for i in range(draw_pile.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp := draw_pile[i]
		draw_pile[i] = draw_pile[j]
		draw_pile[j] = tmp


func remaining() -> int:
	return draw_pile.size()


func discarded() -> int:
	return discard_pile.size()


func card_by_id(id: int) -> PokerCard:
	for card in cards:
		if card.identity() == id:
			return card
	return null


func can_tear() -> bool:
	return cards.size() > LevelCatalog.GRID_SIZE


func tear(card: PokerCard) -> bool:
	if not can_tear() or card not in cards:
		return false
	cards.erase(card)
	draw_pile.erase(card)
	discard_pile.erase(card)
	return true


func ensure_draw(count: int) -> void:
	if draw_pile.size() >= count:
		return
	if discard_pile.is_empty():
		return
	draw_pile.append_array(discard_pile)
	discard_pile.clear()
	shuffle_draw()


func draw_one() -> PokerCard:
	ensure_draw(1)
	if draw_pile.is_empty():
		push_error("PokerDeck: draw_pile empty after reshuffle")
		return null
	return draw_pile.pop_back()


func draw_many(count: int) -> Array[PokerCard]:
	ensure_draw(count)
	var out: Array[PokerCard] = []
	for _i in count:
		var card := draw_one()
		if card == null:
			break
		out.append(card)
	return out


func discard_many(held_cards: Array[PokerCard]) -> void:
	for card in held_cards:
		if card in cards:
			discard_pile.append(card)
