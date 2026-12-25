extends Node2D

# F6 only. Use the live encounter, HUD, controls and cooldowns.
func _enter_tree() -> void:
	$Player/SkillManager.initial_skills.assign(["fireball", "ice_spike"])

func _ready() -> void:
	while not $WorldManager.initialized:
		await get_tree().process_frame
	$Player.character_respawned.connect(_place_player.unbind(1), CONNECT_DEFERRED)
	_place_player()

func _place_player() -> void:
	$Player.global_position = $WorldManager/WorldMap/Encounters/crossroads.global_position + Vector2(-320, 0)
	$Player/Camera2D.reset_smoothing()
