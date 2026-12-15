class_name Sfx
extends Node

## 程序化 8-bit 音效：不依赖任何音频素材，运行时合成 PCM16 波形。
## 用法：add_child(Sfx.new()) 后 Sfx.play("hit")；M 键静音。
## 想换成真素材时，只改 _build_library() 里的流即可，调用方不用动。

const MIX_RATE := 22050
const VOICES := 6

static var muted: bool = false
## 合成的 PCM 只跟代码常量有关、与实例无关：进程内静态缓存一份，重复进入（或外壳预热后）不再重算。
static var _shared_streams: Dictionary = {}

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_voice: int = 0


func _ready() -> void:
	for _i in VOICES:
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		_players.append(player)
	_build_library()


static func prewarm() -> void:
	## 外壳空闲时先把 8 段 PCM 合成好；之后 Sfx.new() 直接复用。
	if _shared_streams.is_empty():
		_shared_streams = _make_streams()


func _build_library() -> void:
	prewarm()
	_streams = _shared_streams


static func _make_streams() -> Dictionary:
	## 名字 → [起始频率, 结束频率, 时长, 波形, 音量]
	return {
		"click": _tone(880.0, 660.0, 0.05, "square", 0.18),
		"attack": _tone(520.0, 240.0, 0.09, "square", 0.22),
		"hit": _tone(300.0, 120.0, 0.10, "square", 0.30),
		"faint": _tone(420.0, 70.0, 0.34, "square", 0.26),
		"skill": _arpeggio([523.25, 659.25, 783.99], 0.07, 0.24),
		"win": _arpeggio([523.25, 659.25, 783.99, 1046.5], 0.11, 0.28),
		"lose": _arpeggio([392.0, 329.63, 261.63], 0.14, 0.26),
		"coin": _arpeggio([1046.5, 1318.5], 0.06, 0.18),
	}


func play(kind: String) -> void:
	if muted or _players.is_empty():
		return
	var stream: AudioStream = _streams.get(kind, null)
	if stream == null:
		return
	var player := _players[_next_voice]
	_next_voice = (_next_voice + 1) % _players.size()
	player.stream = stream
	player.play()


static func toggle_mute() -> bool:
	muted = not muted
	return muted


static func _tone(
	start_hz: float, end_hz: float, seconds: float, wave: String, volume: float
) -> AudioStreamWAV:
	var count := int(MIX_RATE * seconds)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	for i in count:
		var t := float(i) / float(maxi(count, 1))
		var freq := lerpf(start_hz, end_hz, t)
		phase += TAU * freq / MIX_RATE
		var s := 0.0
		match wave:
			"square":
				s = 1.0 if sin(phase) > 0.0 else -1.0
			"noise":
				s = rng.randf_range(-1.0, 1.0)
			_:
				s = sin(phase)
		var env := pow(1.0 - t, 2.2)
		var v := int(clampf(s * env * volume, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	return _wav(data)


static func _arpeggio(notes: Array, note_sec: float, volume: float) -> AudioStreamWAV:
	var per := int(MIX_RATE * note_sec)
	var count := per * notes.size()
	var data := PackedByteArray()
	data.resize(count * 2)
	for n in notes.size():
		var freq := float(notes[n])
		var phase := 0.0
		for i in per:
			var t := float(i) / float(per)
			phase += TAU * freq / MIX_RATE
			var s := 1.0 if sin(phase) > 0.0 else -1.0
			var env := pow(1.0 - t, 1.6)
			var idx := n * per + i
			var v := int(clampf(s * env * volume, -1.0, 1.0) * 32767.0)
			data.encode_s16(idx * 2, v)
	return _wav(data)


static func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	return stream
