extends "res://scripts/enemies/SoldierEnemy.gd"
class_name MeleeEnemy

const SLICES := 24
var half_angle := PI * 0.28
var blade_tint := Color("ff752a")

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
		chase()

func chase() -> void:
	navigate_to_target(current_target.global_position)
	move_and_slide()

# This local polygon is shared by the ground warning and the single contact query.
func strike_sector() -> PackedVector2Array:
	var points := PackedVector2Array([Vector2.ZERO])
	for i in range(SLICES + 1):
		var angle := lerpf(-half_angle, half_angle, float(i) / SLICES)
		points.append(aim.rotated(angle) * attack_range)
	return points

func release_attack() -> void:
	CombatFeedback.emit_at(get_tree().current_scene, global_position, &"slash", true)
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
			hit_target()
			return

func hit_target() -> void:
	CombatFX.burst(self, current_target.global_position - aim * 12, &"slash", aim)
	current_target.take_damage(current_attack_damage, self)

func get_ai_description() -> String:
	return "近战小兵AI - 追击、锁定方向、近身横斩"
