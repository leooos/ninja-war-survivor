extends Node
## Autoload: state for the active run (HP, chakra/XP, jutsus, phase, flags).
## Stub only — filled by systems during the combat spike.

enum Phase { NONE, LOADING, PLAYING, LEVEL_UP, SPECIAL, BOSS, VICTORY, DEFEAT }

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
	phase = Phase.PLAYING
