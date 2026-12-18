class_name PokerDeck
extends RefCounted
## 52 张标准牌：抽牌 / 弃牌；不够时把弃牌洗回。


var cards: Array[PokerCard] = [] ## 一趟内固定的 52 个实体，改花色不换对象。
var draw_pile: Array[PokerCard] = []
var discard_pile: Array[PokerCard] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(seed_value: int = -1) -> void:
	if seed_value < 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value
	if cards.is_empty():
		for suit_i in PokerCard.Suit.size():
			for rank in range(1, 14):
				cards.append(PokerCard.new(suit_i as PokerCard.Suit, rank))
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


func discard_many(cards: Array) -> void:
	for item in cards:
		var card := item as PokerCard
		if card != null:
			discard_pile.append(card)
