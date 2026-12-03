extends Node
## Autoload: state for the active run (HP, chakra/XP, jutsus, phase, flags).

enum Phase { NONE, LOADING, PLAYING, LEVEL_UP, SPECIAL, BOSS, VICTORY, DEFEAT }

const DEFAULT_MAX_HP := 100.0
const SPIKE_JUTSU_IDS := ["kunai_barrage", "shuriken_kage_bunshin"]

var phase: Phase = Phase.NONE
var hp: float = 0.0
var max_hp: float = 0.0
var chakra_xp: float = 0.0
var level: int = 1
var special_charge: float = 0.0
var active_jutsus: Array = []
var current_phase_id: String = ""
var current_wave: int = 0


func reset() -> void:
	phase = Phase.LOADING
	hp = 0.0
	max_hp = 0.0
	chakra_xp = 0.0
	level = 1
	special_charge = 0.0
	active_jutsus.clear()
	current_phase_id = ""
	current_wave = 0


func begin_run() -> void:
	reset()
	max_hp = DEFAULT_MAX_HP
	hp = max_hp
	phase = Phase.PLAYING
	active_jutsus = _spike_starting_jutsus()


func _spike_starting_jutsus() -> Array:
	var out: Array = []
	for id in SPIKE_JUTSU_IDS:
		var def := ConfigLoader.jutsu_by_id(id)
		if def.is_empty():
			push_warning("RunState: missing jutsu %s" % id)
			continue
		if not bool(def.get("auto_cast", false)):
			continue
		out.append({"id": id, "level": 1, "name": str(def.get("name", id))})
	return out
