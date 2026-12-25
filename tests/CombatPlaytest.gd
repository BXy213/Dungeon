extends Node2D

# F6 only. Use the live encounter, HUD, controls and cooldowns.
const CAMPS := ["crossroads", "west_ruins", "elite_pass", "boss_court"]
var camp_index := 0

func _enter_tree() -> void:
	$Player/SkillManager.initial_skills.assign(SkillRegistry.get_skill_ids())

func _ready() -> void:
	while not $WorldManager.initialized:
		await get_tree().process_frame
	$Player.character_respawned.connect(_place_player.unbind(1), CONNECT_DEFERRED)
	_place_player()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_F1, KEY_F2, KEY_F3, KEY_F4]:
		if $WorldManager.initialized and not $Player.is_dead:
			camp_index = event.keycode - KEY_F1
			_place_player()
			get_viewport().set_input_as_handled()

func _place_player() -> void:
	var camp := $WorldManager/WorldMap/Encounters.get_node(CAMPS[camp_index]) as EncounterPoint
	var offset := Vector2(-320, 0) if camp_index == 0 else Vector2(0, 300)
	var position_in_camp: Vector2 = $WorldManager.find_spawn_position(camp.global_position + offset, camp.global_position)
	if not position_in_camp.is_finite():
		return
	$Player.global_position = position_in_camp
	$Player/Camera2D.reset_smoothing()
