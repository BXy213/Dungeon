class_name EliteEnemy
extends MeleeEnemy

const POISON_RANGE := 40.0
const POISON_COOLDOWN := 8.0
var poison_attack_chance := 0.3
var poison_ready_in := 0.0
var poisoned_blade := false

func _init():
	super._init()
	body_texture = preload("res://art/enemies/enemy_elite.png")
	body_size = 20.8
	detection_range = 500
	lose_target_distance = 500
	character_name = "精英战士"
	max_health = 200
	health = max_health
	base_speed = 85.0
	base_attack_damage = 20
	attack_range = 150.0
	attack_cooldown = 2.0
	experience_reward = 80
	current_speed = base_speed
	current_attack_damage = base_attack_damage
	half_angle = PI * 0.35
	lock_time = 0.35
	release_time = 0.75
	recovery_time = 0.40

func _physics_process(delta: float) -> void:
	poison_ready_in = maxf(0, poison_ready_in - delta)
	super._physics_process(delta)

func chase() -> void:
	navigate_to_target(current_target.global_position + current_target.velocity * 0.3)
	velocity *= 1.1
	move_and_slide()

func execute_attack(target_position: Vector2, target: Node = null) -> void:
	poisoned_blade = poison_ready_in <= 0 and global_position.distance_to(target_position) <= POISON_RANGE and randf() < poison_attack_chance
	blade_tint = Color("abef37") if poisoned_blade else Color("ffb525")
	super.execute_attack(target_position, target)

func hit_target() -> void:
	var at := current_target.global_position
	FieldArt.play(self, at, &"impact", 44, 0.29)
	super.hit_target()
	if poisoned_blade and not current_target.is_dead and get_distance_to(current_target) <= POISON_RANGE:
		poison_ready_in = POISON_COOLDOWN
		CombatFX.burst(self, at, &"poison_shot", aim)
		current_target.take_damage(int(current_attack_damage * 0.8), self)
		if not current_target.is_dead and current_target.buff_system:
			current_target.buff_system.apply_buff(BuffSystem.BuffType.POISON, 2.0, 8.0, self)

func get_ai_description() -> String:
	return "精英战士AI - 预测追击、重斩、贴身毒刃"
