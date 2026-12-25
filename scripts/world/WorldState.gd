class_name WorldState
extends RefCounted

## Per-run data. Restarting a run intentionally creates a fresh state.
var encounters: Dictionary = {}
var discovered_chunks: Dictionary = {}

func encounter(id: StringName) -> Dictionary:
	if not encounters.has(id):
		encounters[id] = {
			"discovered": false, "cleared": false,
			"dead_members": {}, "rewarded_members": {}
		}
	return encounters[id]
