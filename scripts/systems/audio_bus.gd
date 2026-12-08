extends Node
## Tiny placeholder SFX helper — not an Autoload. Procedural PCM, no asset pack.
## Wired by RunController for dash / hit / level-up / especial.

const BUS_NAME := "Master"
const POOL_SIZE := 6

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _next: int = 0
var plays: Dictionary = {}


func _ready() -> void:
	_streams = {
		"dash": _build_whoosh(),
		"hit": _build_thud(),
		"level_up": _build_chime(),
		"special": _build_bloom(),
	}
	for id in _streams.keys():
		plays[id] = 0
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		p.bus = BUS_NAME
		p.volume_db = -6.0
		add_child(p)
		_players.append(p)


func play(id: String, volume_db: float = -6.0) -> void:
	if not _streams.has(id):
		return
	if _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[id]
	p.volume_db = volume_db
	p.play()
	plays[id] = int(plays.get(id, 0)) + 1


func play_dash() -> void:
	play("dash", -8.0)


func play_hit() -> void:
	play("hit", -10.0)


func play_level_up() -> void:
	play("level_up", -4.0)


func play_special() -> void:
	play("special", -5.0)


func has_stream(id: String) -> bool:
	return _streams.has(id)


func _build_whoosh() -> AudioStreamWAV:
	## Short rising sweep — dash / Shunshin placeholder.
	return _synthesize(0.09, func(t: float, dur: float) -> float:
		var freq := lerpf(180.0, 720.0, t / dur)
		var noise := (randf() * 2.0 - 1.0) * 0.22
		var tone := sin(TAU * freq * t) * 0.55
		return (tone + noise) * _env(t, dur, 0.008, 0.04)
	)


func _build_thud() -> AudioStreamWAV:
	## Soft impact thud — hit feedback placeholder.
	return _synthesize(0.07, func(t: float, dur: float) -> float:
		var thud := sin(TAU * 95.0 * t) * exp(-t * 28.0)
		var click := sin(TAU * 420.0 * t) * exp(-t * 55.0) * 0.35
		return (thud + click) * _env(t, dur, 0.002, 0.03)
	)


func _build_chime() -> AudioStreamWAV:
	## Two-step ascending tone — level-up placeholder.
	return _synthesize(0.22, func(t: float, dur: float) -> float:
		var f1 := 523.25
		var f2 := 659.25
		var tone := sin(TAU * f1 * t) * 0.45
		if t > 0.08:
			tone += sin(TAU * f2 * t) * 0.4
		return tone * _env(t, dur, 0.01, 0.08)
	)


func _build_bloom() -> AudioStreamWAV:
	## Wider bloom chord — especial placeholder.
	return _synthesize(0.28, func(t: float, dur: float) -> float:
		var a := sin(TAU * 196.0 * t) * 0.35
		var b := sin(TAU * 294.0 * t) * 0.28
		var c := sin(TAU * 392.0 * t) * 0.22
		return (a + b + c) * _env(t, dur, 0.02, 0.12)
	)


func _env(t: float, dur: float, attack: float, release: float) -> float:
	var env := 1.0
	if t < attack:
		env = t / maxf(attack, 0.0001)
	elif t > dur - release:
		env = maxf(0.0, (dur - t) / maxf(release, 0.0001))
	return env


func _synthesize(duration: float, sample_fn: Callable) -> AudioStreamWAV:
	var sample_rate := 22050
	var n := maxi(1, int(sample_rate * duration))
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / float(sample_rate)
		var sample := clampf(float(sample_fn.call(t, duration)), -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	return stream
