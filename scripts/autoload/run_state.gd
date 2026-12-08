extends Node
## Autoload: state for the active run (HP, chakra/XP, jutsus, phase, flags).

enum Phase { NONE, LOADING, PLAYING, LEVEL_UP, SPECIAL, BOSS, VICTORY, DEFEAT }

const DEFAULT_MAX_HP := 100.0
## MVP start loadout: one of each family (projétil / aura / área). Canon only (arch C).
const MVP_START_JUTSU_IDS := ["kunai_barrage", "raiton_chidori_nagashi", "katon_goukakyuu"]
## Extra runtime-supported ids — canon only (arch decision C: avoid ⚠️ playable).
## Post-MVP types: linha / barreira / cura / projétil variantes / orbital / invocação.
## Axis 4 unlocked housenka/suiryuudan; axis 2 adds dedicated multi/grande runtimes.
## `kage_bunshin` unlocks invocação; `kuchiyose_sapo` / tajuu stay type-fallback / evolution.
## `raiton_kirin_mini` (alvo aleatório) stays out — canon:false.
const MVP_SUPPORTED_JUTSU_IDS := [
	"kunai_barrage",
	"shuriken_kage_bunshin",
	"katon_housenka",
	"suiton_suiryuudan",
	"raiton_chidori_nagashi",
	"katon_goukakyuu",
	"fuuton_shinkuuha",
	"doton_doryuuheki",
	"byakugou_cura",
	"rasengan",
	"kage_bunshin",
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
	var type_name := str(def.get("type", ""))
	if not ConfigLoader.is_mvp_jutsu_type(type_name):
		push_warning("RunState: jutsu %s type '%s' not in MVP subset" % [id, type_name])
		return false
	if not MVP_SUPPORTED_JUTSU_IDS.has(id):
		push_warning("RunState: jutsu %s not in MVP runtime-supported pool" % id)
		return false
	for i in active_jutsus.size():
		var slot: Dictionary = active_jutsus[i]
		if str(slot.get("id", "")) == id:
			slot["level"] = level
			active_jutsus[i] = slot
			return true
	active_jutsus.append({"id": id, "level": level, "name": str(def.get("name", id))})
	return true


func owned_jutsu_level(id: String) -> int:
	## 0 if not equipped.
	for slot in active_jutsus:
		if str(slot.get("id", "")) == id:
			return int(slot.get("level", 1))
	return 0


func evolution_requires_met(requires: Array) -> bool:
	## True when every `id:level` in requires is owned at that level or higher.
	if requires.is_empty():
		return false
	for spec in requires:
		var parsed := ConfigLoader.parse_evolution_require(str(spec))
		if parsed.is_empty():
			return false
		if owned_jutsu_level(str(parsed["id"])) < int(parsed["level"]):
			return false
	return true


func eligible_evolution_offers() -> Array:
	## Evolutions whose requires are met and whose result is MVP runtime-ready + canon.
	## Results are NOT unlocked via the random MVP_SUPPORTED pool — only via evolution.
	var out: Array = []
	for evo in ConfigLoader.evolutions():
		if bool(evo.get("canon", true)) == false:
			continue
		var requires: Array = evo.get("requires", [])
		if not evolution_requires_met(requires):
			continue
		var result_ref := str(evo.get("result", ""))
		var def := ConfigLoader.resolve_jutsu_ref(result_ref)
		if not ConfigLoader.is_mvp_runtime_jutsu(def, true):
			continue
		var result_id := str(def.get("id", ""))
		if result_id.is_empty():
			continue
		if owned_jutsu_level(result_id) > 0:
			continue
		var req_labels: Array = []
		for spec in requires:
			req_labels.append(str(spec))
		out.append({
			"kind": "evolution",
			"id": result_id,
			"name": str(def.get("name", result_id)),
			"type": str(def.get("type", "")),
			"description": str(def.get("description", "")),
			"from_level": 0,
			"to_level": 1,
			"requires": req_labels,
			"result": result_id,
		})
	return out


func build_level_up_offers(count: int = 3) -> Array:
	## Vampire Survivors-style offers.
	## Priority (fill up to `count`):
	##   1) Eligible evolutions (JSON order; prefer over random unlocks)
	##   2) Upgrades of owned MVP-ready jutsus (incl. already-evolved results)
	##   3) Unlocks of missing MVP_SUPPORTED ids
	## Filler pool (2+3) is shuffled; evolutions keep JSON order at the front.
	var max_level := int(ConfigLoader.jutsus.get("max_level", 9))
	var evolutions: Array = eligible_evolution_offers()
	var filler: Array = []
	var seen_ids: Dictionary = {}
	for evo in evolutions:
		seen_ids[str(evo.get("id", ""))] = true

	# Upgrades: any owned MVP-ready jutsu below max (supported pool + evolved results).
	for slot in active_jutsus:
		var id := str(slot.get("id", ""))
		if id.is_empty() or seen_ids.has(id):
			continue
		var def := ConfigLoader.jutsu_by_id(id)
		if not ConfigLoader.is_mvp_runtime_jutsu(def, true):
			continue
		var current := int(slot.get("level", 1))
		if current <= 0 or current >= max_level:
			continue
		seen_ids[id] = true
		filler.append({
			"kind": "upgrade",
			"id": id,
			"name": str(def.get("name", id)),
			"type": str(def.get("type", "")),
			"description": str(def.get("description", "")),
			"from_level": current,
			"to_level": current + 1,
		})

	# Unlocks: missing MVP_SUPPORTED ids only (evolution results stay evolution-gated).
	for id in MVP_SUPPORTED_JUTSU_IDS:
		if seen_ids.has(id):
			continue
		var def := ConfigLoader.jutsu_by_id(id)
		if not ConfigLoader.is_mvp_runtime_jutsu(def, true):
			continue
		if owned_jutsu_level(id) > 0:
			continue
		seen_ids[id] = true
		filler.append({
			"kind": "unlock",
			"id": id,
			"name": str(def.get("name", id)),
			"type": str(def.get("type", "")),
			"description": str(def.get("description", "")),
			"from_level": 0,
			"to_level": 1,
		})

	filler.shuffle()
	var offers: Array = []
	for evo in evolutions:
		if offers.size() >= count:
			break
		offers.append(evo)
	for item in filler:
		if offers.size() >= count:
			break
		offers.append(item)
	return offers


func equip_evolution_result(id: String, level: int = 1) -> bool:
	## Equip an evolution result: MVP type + canon required; not limited to MVP_SUPPORTED list.
	var def := ConfigLoader.jutsu_by_id(id)
	if not ConfigLoader.is_mvp_runtime_jutsu(def, true):
		push_warning("RunState: evolution result %s not MVP runtime-ready" % id)
		return false
	for i in active_jutsus.size():
		var slot: Dictionary = active_jutsus[i]
		if str(slot.get("id", "")) == id:
			slot["level"] = level
			active_jutsus[i] = slot
			return true
	active_jutsus.append({"id": id, "level": level, "name": str(def.get("name", id))})
	return true


func apply_level_up_choice(choice: Dictionary) -> bool:
	## Apply one level-up offer (evolution, unlock, or upgrade). Returns false if invalid.
	var id := str(choice.get("id", ""))
	if id.is_empty():
		return false
	var kind := str(choice.get("kind", ""))
	var max_level := int(ConfigLoader.jutsus.get("max_level", 9))
	if kind == "evolution":
		# Keep prerequisites; add result at level 1 (JSON has no consume/replace flag).
		var requires: Array = choice.get("requires", [])
		if requires.is_empty():
			# Recover requires from config if the offer omitted them.
			for evo in ConfigLoader.evolutions():
				var def := ConfigLoader.resolve_jutsu_ref(str(evo.get("result", "")))
				if str(def.get("id", "")) == id:
					requires = evo.get("requires", [])
					break
		if not evolution_requires_met(requires):
			return false
		if owned_jutsu_level(id) > 0:
			return false
		return equip_evolution_result(id, 1)
	if kind == "unlock":
		if owned_jutsu_level(id) > 0:
			return false
		return equip_jutsu(id, 1)
	if kind == "upgrade":
		var current := owned_jutsu_level(id)
		if current <= 0:
			return false
		if current >= max_level:
			return false
		# Evolved results may not be in MVP_SUPPORTED — still allow level bumps.
		if MVP_SUPPORTED_JUTSU_IDS.has(id):
			return equip_jutsu(id, current + 1)
		return equip_evolution_result(id, current + 1)
	# Fallback: treat bare id as unlock-or-upgrade.
	var owned := owned_jutsu_level(id)
	if owned <= 0:
		return equip_jutsu(id, 1)
	if owned >= max_level:
		return false
	return equip_jutsu(id, owned + 1)
