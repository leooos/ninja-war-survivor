extends Node
## System stub: waves/phases from phases_config + enemies_config.
## Spawns via Swarm; no campaign ifs in the gameplay loop.


func _ready() -> void:
	print("WaveDirector: stub ready (%d mvp phases)" % ConfigLoader.mvp_phases().size())
