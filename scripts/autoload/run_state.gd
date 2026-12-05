extends Node
## Autoload: state for the active run (HP, chakra/XP, jutsus, phase, flags).

enum Phase { NONE, LOADING, PLAYING, LEVEL_UP, SPECIAL, BOSS, VICTORY, DEFEAT }

const DEFAULT_MAX_HP := 100.0
## MVP start loadout: one of each family (projétil / aura / área). Canon only (arch C).
const MVP_START_JUTSU_IDS := ["kunai_barrage", "raiton_chidori_nagashi", "katon_goukakyuu"]
## Extra runtime-supported MVP ids — canon only (arch decision C: avoid ⚠️ playable).
const MVP_SUPPORTED_JUTSU_IDS := [
	"kunai_barrage",
	"shuriken_kage_bunshin",
	"raiton_chidori_nagashi",
	"katon_goukakyuu",
]

var phase: Phase = Phase.NONE
var hp: float = 0.0
var max_hp: float = 0.0
var chakra_xp: float = 0.0
var level: int = 1
var special_charge: float = 0.0
## Multiplier applied to AutoCast / special stub damage while transform is active.
var damage_multiplier: float = 1.0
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
	damage_multiplier = 1.0
	active_jutsus.clear()
	current_phase_id = ""
	current_wave = 0


func begin_run() -> void:
	reset()
	max_hp = DEFAULT_MAX_HP
	hp = max_hp
	phase = Phase.PLAYING
	active_jutsus = _mvp_starting_jutsus()


func _mvp_starting_jutsus() -> Array:
	var out: Array = []
	for id in MVP_START_JUTSU_IDS:
		var def := ConfigLoader.jutsu_by_id(id)
		if def.is_empty():
			push_warning("RunState: missing jutsu %s" % id)
			continue
		if not bool(def.get("auto_cast", false)):
			continue
		if bool(def.get("canon", true)) == false:
			push_warning("RunState: skipping non-canon start jutsu %s (arch C)" % id)
			continue
		var type_name := str(def.get("type", ""))
		if not ConfigLoader.is_mvp_jutsu_type(type_name):
			push_warning("RunState: jutsu %s type '%s' not in MVP subset" % [id, type_name])
			continue
		out.append({"id": id, "level": 1, "name": str(def.get("name", id))})
	return out


func equip_jutsu(id: String, level: int = 1) -> bool:
	## Add or replace a slot so smoke / debug can exercise supported types.
	## MVP playable rejects non-canon (arch C).
	var def := ConfigLoader.jutsu_by_id(id)
	if def.is_empty():
		return false
	if bool(def.get("canon", true)) == false:
		push_warning("RunState: refusing non-canon jutsu %s for MVP playable" % id)
		return false
	for i in active_jutsus.size():
		var slot: Dictionary = active_jutsus[i]
		if str(slot.get("id", "")) == id:
			slot["level"] = level
			active_jutsus[i] = slot
			return true
	active_jutsus.append({"id": id, "level": level, "name": str(def.get("name", id))})
	return true
