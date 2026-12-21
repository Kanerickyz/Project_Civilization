extends AudioStreamPlayer
## 原创筹码叩响：每拍只播一个短样本，叠拍的力度在样本内混合。

const SAMPLE_RATE := 32000
const STEP_SEMITONES := 1.5
const MAX_SEMITONES := 16.0

var _card: AudioStreamWAV
var _multiplier: AudioStreamWAV
var _credit: AudioStreamWAV


func _ready() -> void:
	# 沿用 Master 音量（包括设置里的静音），给翻牌音和后续音效留余量。
	volume_db = -8.0
	_card = _make_clack(0.085, [0.0], [1.0], [1.0])
	_multiplier = _make_clack(0.104, [0.0, 0.024], [0.58, 1.0], [0.94, 1.0])
	_credit = _make_clack(0.155, [0.0, 0.023, 0.046], [0.42, 0.58, 1.0], [1.2, 1.05, 0.76])


func play_card(index: int) -> void:
	_play_cue(_card, index * STEP_SEMITONES)


func play_multiplier(card_count: int, index: int) -> void:
	_play_cue(_multiplier, (card_count + index) * STEP_SEMITONES + 2.0)


func play_credit() -> void:
	_play_cue(_credit, 0.0)


func _play_cue(cue: AudioStreamWAV, semitones: float) -> void:
	stop()
	stream = cue
	pitch_scale = pow(2.0, minf(semitones, MAX_SEMITONES) / 12.0)
	play()


static func _make_clack(duration: float, offsets: Array[float], accents: Array[float], tunings: Array[float]) -> AudioStreamWAV:
	var sample_count := roundi(SAMPLE_RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	for i in sample_count:
		var time := float(i) / SAMPLE_RATE
		var value := 0.0
		for hit in offsets.size():
			var age := time - offsets[hit]
			if age >= 0.0:
				value += accents[hit] * _impact(age, tunings[hit])
		var tail := smoothstep(0.0, 0.01, duration - time)
		pcm.encode_s16(i * 2, roundi(value * tail * 32767.0))
	var cue := AudioStreamWAV.new()
	cue.format = AudioStreamWAV.FORMAT_16_BITS
	cue.mix_rate = SAMPLE_RATE
	cue.data = pcm
	return cue


static func _impact(age: float, tuning: float) -> float:
	var phase := TAU * age * tuning
	var body := 0.30 * sin(phase * 580.0) * exp(-age * 92.0)
	var rim := 0.18 * sin(phase * 1030.0) * exp(-age * 135.0)
	var edge := (0.12 * sin(phase * 1870.0) + 0.06 * sin(phase * 2830.0)) * exp(-age * 340.0)
	return (body + rim + edge) * smoothstep(0.0, 0.0014, age)
