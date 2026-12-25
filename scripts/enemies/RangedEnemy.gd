extends "res://scripts/enemies/SoldierEnemy.gd"
class_name RangedEnemy

var preferred_distance := 250.0
var min_distance := 100.0
var max_distance := 350.0
var strafe_timer := 0.0
var strafe_direction := Vector2.ZERO

func _init():
	super._init()
	body_texture = preload("res://art/enemies/enemy_ranged.png")
	body_size = 14.4
	uses_bow = true
	lock_time = 0.35
	release_time = 0.55
	recovery_time = 0.20
	detection_range = 500.0
	lose_target_distance = 600.0
	character_name = "远程小兵"
	max_health = 80
	health = max_health
	base_speed = 30.0
	base_attack_damage = 10
	attack_range = 500.0
	attack_cooldown = 1.5
	experience_reward = 35
	current_speed = base_speed
	current_attack_damage = base_attack_damage

func _ready() -> void:
	super._ready()
	_reset_strafe()

func _reset_strafe() -> void:
	strafe_timer = randf_range(1.0, 3.0)
	strafe_direction = Vector2.from_angle(randf() * TAU)

func _process(delta: float) -> void:
	if not can_process_enemy_ai() or attack_time >= 0:
		return
	strafe_timer -= delta
	if strafe_timer <= 0:
		_reset_strafe()

func pursue_or_attack(distance: float) -> void:
	var direction := global_position.direction_to(current_target.global_position)
	if distance < min_distance:
		move_towards(global_position - direction * 50, 1.0)
	elif distance > max_distance:
		move_towards(current_target.global_position - direction * preferred_distance, 0.8)
	elif can_attack():
		perform_attack(current_target.global_position, current_target)
		return
	else:
		var step := direction.orthogonal() * strafe_direction.x + direction * strafe_direction.y
		move_towards(global_position + step * 50, 0.7)
	move_and_slide()

func release_attack() -> void:
	# Spawn at the drawn bow, without jumping past an intervening wall.
	var offset := 18.0 if clear_distance(aim, 34.0) >= 34.0 else 0.0
	create_attack_projectile(global_position + aim * attack_range, offset)

func set_projectile_appearance(projectile: Node) -> void:
	projectile.visual_id = &"arrow"
	projectile.speed = 350

func get_ai_description() -> String:
	return "远程小兵AI - 侧移游走、拉弓瞄准、锁定放箭"
