extends "res://scripts/enemies/SoldierEnemy.gd"
class_name MeleeEnemy

const HALF_ANGLE := PI * 0.28
const SLICES := 24

func _init():
	super._init()
	body_texture = preload("res://art/enemies/enemy_melee.png")
	character_name = "近战小兵"
	max_health = 100
	health = max_health
	base_speed = 55.0
	base_attack_damage = 12
	attack_range = 90.0
	attack_cooldown = 1.8
	experience_reward = 30
	current_speed = base_speed
	current_attack_damage = base_attack_damage

func pursue_or_attack(distance: float) -> void:
	var direction := global_position.direction_to(current_target.global_position)
	if distance <= attack_range and clear_distance(direction, distance) >= distance:
		if can_attack():
			perform_attack(current_target.global_position, current_target)
	else:
		navigate_to_target(current_target.global_position)
		move_and_slide()

# This local polygon is shared by the ground warning and the single contact query.
func strike_sector() -> PackedVector2Array:
	var points := PackedVector2Array([Vector2.ZERO])
	for i in range(SLICES + 1):
		var angle := lerpf(-HALF_ANGLE, HALF_ANGLE, float(i) / SLICES)
		points.append(aim.rotated(angle) * attack_range)
	return points

func release_attack() -> void:
	var delta_pos := current_target.global_position - global_position
	if clear_distance(delta_pos.normalized(), delta_pos.length()) < delta_pos.length():
		return
	var shape := ConvexPolygonShape2D.new()
	shape.points = strike_sector()
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = global_transform
	query.collision_mask = Constants.LAYER_PLAYER
	for contact in get_world_2d().direct_space_state.intersect_shape(query):
		if contact.collider == current_target:
			CombatFX.burst(self, current_target.global_position - aim * 12, &"slash", aim)
			current_target.take_damage(current_attack_damage, self)
			return

func get_ai_description() -> String:
	return "近战小兵AI - 追击、锁定方向、近身横斩"
