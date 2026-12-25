class_name CombatFeedback
extends Node

# One mixer per match. Each sound has a short retrigger interval so volleys
# and chain hits don't multiply the volume. No random gameplay state is used.
const STRIKE := preload("res://art/audio/strike.wav")
const CHIME := preload("res://art/audio/chime.wav")
const SHATTER := preload("res://art/audio/shatter.wav")
const SLAM := preload("res://art/audio/slam.wav")
const SLIME := preload("res://art/audio/slime.wav")
const RUSH := preload("res://art/audio/rush.wav")
const MAX_VOICES := 10
const KICK_DURATION := 0.14
var last_played := {}
var clock := 0.0
var kick := 0.0
var remaining := 0.0
@onready var camera: Camera2D = $"../Player/Camera2D"

static func emit_at(scene: Node, at: Vector2, style: StringName, launch := false) -> void:
	var mixer := scene.get_node_or_null("CombatFeedback") as CombatFeedback
	if mixer:
		mixer._play(at, style, launch)

func _play(at: Vector2, style: StringName, launch: bool) -> void:
	if not is_instance_valid(camera) or camera.global_position.distance_to(at) >= 840:
		return
	var sound: AudioStream = RUSH if launch else STRIKE
	var pitch := 1.0
	match style:
		&"impact", &"boss_blast":
			sound = SLAM
			var distance := camera.global_position.distance_to(at)
			if distance < 420:
				kick = 2.6 * (1 - distance / 420)
				remaining = KICK_DURATION
		&"fireball", &"shockwave":
			sound = RUSH if launch else SLAM
			pitch = 1.26
		&"heal", &"mana_restore", &"mend", &"frost_armor", &"summon", &"blink":
			sound = CHIME
			pitch = 0.72 if style == &"summon" else 1.12
		&"ice_spike", &"chain_lightning", &"prison_snap":
			sound = RUSH if launch else SHATTER
		&"slime", &"slime_mini", &"split", &"poison_shot":
			sound = SLIME
			pitch = 1.32 if style == &"slime_mini" else 1.0
		&"fuse", &"boss_warning", &"meteor", &"flame_storm", &"void_prison", &"drain_life":
			sound = RUSH
			pitch = 0.73
		&"basic", &"arrow", &"split_shot":
			pitch = 1.5 if launch else 1.26
	if clock - last_played.get(sound, -1.0) < 0.065 or get_child_count() >= MAX_VOICES:
		return
	last_played[sound] = clock
	var voice := AudioStreamPlayer2D.new()
	voice.stream = sound
	voice.max_distance = 840
	voice.volume_db = -16 if launch else -10
	voice.pitch_scale = pitch
	voice.finished.connect(voice.queue_free)
	add_child(voice)
	voice.global_position = at
	voice.play()

func _process(delta: float) -> void:
	clock += delta
	if remaining <= 0 or not is_instance_valid(camera):
		return
	remaining = maxf(0.0, remaining - delta)
	var u := remaining / KICK_DURATION
	camera.offset = Vector2(sin(u * 13), cos(u * 21)) * u * kick
