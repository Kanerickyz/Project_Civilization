class_name PokerCard
extends RefCounted
## 标准扑克牌（无大小王）。A=1，J/Q/K=11/12/13。


enum Suit {
	SPADES,
	HEARTS,
	DIAMONDS,
	CLUBS,
}

const SUIT_SYMBOLS := {
	Suit.SPADES: "♠",
	Suit.HEARTS: "♥",
	Suit.DIAMONDS: "♦",
	Suit.CLUBS: "♣",
}

const SUIT_NAMES := {
	Suit.SPADES: "黑桃",
	Suit.HEARTS: "红心",
	Suit.DIAMONDS: "方块",
	Suit.CLUBS: "梅花",
}

var suit: Suit = Suit.SPADES
var rank: int = 1 ## 1=A … 13=K
var converted := false ## 随实体保留，即使重新改回原花色也有印记。
var enchanted := false ## 扣除爆牌点。
var neighbor_enchanted := false ## 停牌时至少有一张正交邻牌已翻开，则提高本张牌分。
var _original_suit: Suit


func _init(p_suit: Suit = Suit.SPADES, p_rank: int = 1) -> void:
	suit = p_suit
	_original_suit = p_suit
	rank = clampi(p_rank, 1, 13)


func is_red() -> bool:
	return suit == Suit.HEARTS or suit == Suit.DIAMONDS


func suit_symbol() -> String:
	return str(SUIT_SYMBOLS.get(suit, "?"))


func rank_label() -> String:
	match rank:
		1:
			return "A"
		11:
			return "J"
		12:
			return "Q"
		13:
			return "K"
		_:
			return str(rank)


func face_label() -> String:
	return "%s%s" % [rank_label(), suit_symbol()]


func identity() -> int:
	return int(_original_suit) * 13 + rank - 1


func original_face_label() -> String:
	return "%s%s" % [rank_label(), SUIT_SYMBOLS[_original_suit]]


## 二十一点基础点：A 记 1，JQK 记 10；软 A 由 BlackjackScore 处理。
func hard_points() -> int:
	if rank >= 10:
		return 10
	return rank


func convert_to(new_suit: Suit) -> void:
	suit = new_suit
	converted = true


func duplicate_card() -> PokerCard:
	var copy := PokerCard.new(_original_suit, rank)
	copy.suit = suit
	copy.converted = converted
	copy.enchanted = enchanted
	copy.neighbor_enchanted = neighbor_enchanted
	return copy
