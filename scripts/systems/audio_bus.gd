extends Node
## Tiny placeholder SFX helper — not an Autoload. Procedural PCM, no asset pack.
## Wired by RunController for dash / hit variants / cast / summon / death / ambient.

const BUS_NAME := "Master"
const SFX_BUS := "SFX"
const AMBIENT_BUS := "Ambient"
const POOL_SIZE := 10

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _next: int = 0
var plays: Dictionary = {}
var _ambient: AudioStreamPlayer
var _buses_ready: bool = false
var _hit_enemy_cooldown: float = 0.0
var _cast_cooldown: float = 0.0


func _ready() -> void:
	_ensure_buses()
	_streams = {
		"dash": _build_whoosh(),
		"hit": _build_thud(),
		"hit_enemy": _build_hit_enemy(),
		"cast": _build_cast(),
		"summon": _build_summon(),
		"death": _build_death(),
		"pickup": _build_pickup(),
		"level_up": _build_chime(),
		"special": _build_bloom(),
	}
	for id in _streams.keys():
		plays[id] = 0
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		p.bus = SFX_BUS
		p.volume_db = -6.0
		add_child(p)
		_players.append(p)
	_ambient = AudioStreamPlayer.new()
	_ambient.name = "AmbientDrone"
	_ambient.bus = AMBIENT_BUS
	_ambient.stream = _build_ambient()
	_ambient.volume_db = -22.0
	_ambient.autoplay = false
	add_child(_ambient)


func _process(delta: float) -> void:
	_hit_enemy_cooldown = maxf(0.0, _hit_enemy_cooldown - delta)
	_cast_cooldown = maxf(0.0, _cast_cooldown - delta)


func start_ambient() -> void:
	if _ambient and not _ambient.playing:
		_ambient.play()


func stop_ambient() -> void:
	if _ambient and _ambient.playing:
		_ambient.stop()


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


func play_hit_enemy(killed: bool = false) -> void:
	## Aura/swarm hits are frequent — throttle non-kill taps.
	if not killed and _hit_enemy_cooldown > 0.0:
		return
	_hit_enemy_cooldown = 0.045
	play("hit_enemy", -11.0 if killed else -14.0)


func play_cast() -> void:
	if _cast_cooldown > 0.0:
		return
	_cast_cooldown = 0.08
	play("cast", -13.0)


func play_summon() -> void:
	play("summon", -9.0)


func play_death() -> void:
	play("death", -4.0)


func play_pickup() -> void:
	play("pickup", -16.0)


func play_level_up() -> void:
	play("level_up", -4.0)


func play_special() -> void:
	play("special", -5.0)


func has_stream(id: String) -> bool:
	return _streams.has(id)


func _ensure_buses() -> void:
	if _buses_ready:
		return
	_buses_ready = true
	# Soft hierarchy under Master — keeps ambient quieter without an Autoload mixer.
	_ensure_bus(SFX_BUS, -2.0)
	_ensure_bus(AMBIENT_BUS, -8.0)
	var master_idx := AudioServer.get_bus_index(BUS_NAME)
	if master_idx >= 0:
		AudioServer.set_bus_volume_db(master_idx, -1.0)


func _ensure_bus(bus_name: String, volume_db: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		var master_idx := AudioServer.get_bus_index(BUS_NAME)
		if master_idx >= 0:
			AudioServer.set_bus_send(idx, BUS_NAME)
	AudioServer.set_bus_volume_db(idx, volume_db)


func _build_whoosh() -> AudioStreamWAV:
	## Short rising sweep — dash / Shunshin placeholder.
	return _synthesize(0.09, func(t: float, dur: float) -> float:
		var freq := lerpf(180.0, 720.0, t / dur)
		var noise := (randf() * 2.0 - 1.0) * 0.22
		var tone := sin(TAU * freq * t) * 0.55
		return (tone + noise) * _env(t, dur, 0.008, 0.04)
	)


func _build_thud() -> AudioStreamWAV:
	## Soft impact thud — player hit feedback.
	return _synthesize(0.07, func(t: float, dur: float) -> float:
		var thud := sin(TAU * 95.0 * t) * exp(-t * 28.0)
		var click := sin(TAU * 420.0 * t) * exp(-t * 55.0) * 0.35
		return (thud + click) * _env(t, dur, 0.002, 0.03)
	)


func _build_hit_enemy() -> AudioStreamWAV:
	## Lighter tap — enemy damage (distinct from player hurt).
	return _synthesize(0.045, func(t: float, dur: float) -> float:
		var tick := sin(TAU * 680.0 * t) * exp(-t * 48.0)
		var body := sin(TAU * 180.0 * t) * exp(-t * 36.0) * 0.45
		var noise := (randf() * 2.0 - 1.0) * exp(-t * 60.0) * 0.18
		return (tick + body + noise) * _env(t, dur, 0.001, 0.02)
	)


func _build_cast() -> AudioStreamWAV:
	## Brief seal flick — AutoCast jutsu fire.
	return _synthesize(0.08, func(t: float, dur: float) -> float:
		var sweep := sin(TAU * lerpf(420.0, 980.0, t / dur) * t) * 0.4
		var spark := sin(TAU * 1400.0 * t) * exp(-t * 40.0) * 0.25
		var air := (randf() * 2.0 - 1.0) * 0.12 * exp(-t * 18.0)
		return (sweep + spark + air) * _env(t, dur, 0.004, 0.03)
	)


func _build_summon() -> AudioStreamWAV:
	## Soft poof + low boom — invocação spawn.
	return _synthesize(0.16, func(t: float, dur: float) -> float:
		var boom := sin(TAU * 70.0 * t) * exp(-t * 14.0) * 0.55
		var puff := (randf() * 2.0 - 1.0) * exp(-t * 12.0) * 0.4
		var ring := sin(TAU * 320.0 * t) * exp(-t * 22.0) * 0.22
		return (boom + puff + ring) * _env(t, dur, 0.01, 0.06)
	)


func _build_death() -> AudioStreamWAV:
	## Descending fall — player defeat sting.
	return _synthesize(0.32, func(t: float, dur: float) -> float:
		var freq := lerpf(260.0, 70.0, t / dur)
		var tone := sin(TAU * freq * t) * 0.5
		var sub := sin(TAU * freq * 0.5 * t) * 0.28
		var noise := (randf() * 2.0 - 1.0) * 0.1 * (1.0 - t / dur)
		return (tone + sub + noise) * _env(t, dur, 0.015, 0.12)
	)


func _build_pickup() -> AudioStreamWAV:
	## Tiny chakra blip.
	return _synthesize(0.05, func(t: float, dur: float) -> float:
		var tone := sin(TAU * 880.0 * t) * exp(-t * 28.0) * 0.4
		var over := sin(TAU * 1320.0 * t) * exp(-t * 40.0) * 0.2
		return (tone + over) * _env(t, dur, 0.002, 0.02)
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


func _build_ambient() -> AudioStreamWAV:
	## Very soft looping night drone — kept quiet under SFX.
	var stream := _synthesize(1.6, func(t: float, _dur: float) -> float:
		var a := sin(TAU * 55.0 * t) * 0.18
		var b := sin(TAU * 82.5 * t) * 0.1
		var c := sin(TAU * 110.0 * t + 0.4) * 0.06
		var breath := 0.65 + 0.35 * sin(TAU * t / 1.6)
		return (a + b + c) * breath * 0.35
	)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.data.size() / 2)
	return stream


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
