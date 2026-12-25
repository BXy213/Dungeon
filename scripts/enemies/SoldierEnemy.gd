class_name SoldierEnemy
extends EnemyCharacter

# A single physics clock drives the locked direction, release and recovery.
# The visual nodes sample it and never apply damage.
var current_target: CharacterBase
var detection_range := 400.0
var lose_target_distance := 400.0
var body_texture: Texture2D
var body_size := 16.0
var uses_bow := false
var lock_time := 0.20
var release_time := 0.45
var recovery_time := 0.30
var attack_time := -1.0
var aim := Vector2.LEFT
var pose: SoldierPose
var warning: AttackWarning

func _ready() -> void:
	super._ready()
	if not sprite:
		sprite = Sprite2D.new()
		sprite.name = "Sprite2D"
		add_child(sprite)
	sprite.texture = body_texture
	if not has_node("CollisionShape2D"):
		var collision := CollisionShape2D.new()
		collision.name = "CollisionShape2D"
		var box := RectangleShape2D.new()
		box.size = Vector2.ONE * body_size
		collision.shape = box
		add_child(collision)
	if not has_node("HealthBar"):
		create_health_bar()
	var scan := Timer.new()
	scan.wait_time = 0.5
	scan.timeout.connect(_find_target)
	add_child(scan)
	scan.start()
	character_died.connect(_end_attack.unbind(1))

func setup_visuals() -> void:
	warning = AttackWarning.new()
	add_child(warning)
	pose = SoldierPose.new()
	add_child(pose)

func _find_target() -> void:
	if not can_process_enemy_ai() or attack_time >= 0:
		return
	var player := get_tree().get_first_node_in_group(Constants.GROUP_PLAYERS) as CharacterBase
	if not player or player.is_dead:
		current_target = null
	elif get_distance_to(player) <= detection_range:
		current_target = player
	elif get_distance_to(player) > lose_target_distance:
		current_target = null

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not can_process_enemy_ai():
		_end_attack()
		return
	velocity = Vector2.ZERO
	if not is_instance_valid(current_target) or current_target.is_dead:
		_end_attack()
		current_target = null
		return
	if attack_time >= 0:
		_advance_attack(delta)
		return
	sprite.flip_h = current_target.global_position.x > global_position.x
	pursue_or_attack(get_distance_to(current_target))

func pursue_or_attack(_distance: float) -> void:
	pass

func execute_attack(target_position: Vector2, target: Node = null) -> void:
	current_target = target as CharacterBase
	if not current_target:
		current_target = get_tree().get_first_node_in_group(Constants.GROUP_PLAYERS) as CharacterBase
	if not current_target or current_target.is_dead:
		return
	velocity = Vector2.ZERO
	attack_time = 0.0
	aim = global_position.direction_to(target_position)
	if aim.is_zero_approx():
		aim = Vector2.LEFT
	current_target.character_died.connect(_end_attack.unbind(1))
	_update_pose()

func _advance_attack(delta: float) -> void:
	var previous := attack_time
	attack_time += delta
	if is_equal_approx(attack_time, lock_time):
		attack_time = lock_time
	if is_equal_approx(attack_time, release_time):
		attack_time = release_time
	if previous < lock_time:
		var direction := global_position.direction_to(current_target.global_position)
		if not direction.is_zero_approx():
			aim = direction
	if previous < release_time and attack_time >= release_time:
		release_attack()
		# A lethal hit can synchronously cancel the action.
		if attack_time < 0:
			return
	if attack_time >= release_time + recovery_time:
		_end_attack()
	else:
		_update_pose()

func release_attack() -> void:
	pass

func _update_pose() -> void:
	sprite.flip_h = aim.x > 0
	if pose:
		pose.sample()
		warning.sample(self)
		foot_ring.set_charge(attack_time / release_time if attack_time < release_time else 0.0)

func _end_attack() -> void:
	if attack_time < 0:
		return
	attack_time = -1.0
	if is_instance_valid(current_target) and current_target.character_died.is_connected(_end_attack.unbind(1)):
		current_target.character_died.disconnect(_end_attack.unbind(1))
	if pose:
		pose.hide()
		warning.hide()
		foot_ring.set_charge(0.0)
		sprite.show()
	if current_state == CharacterState.ATTACKING:
		change_state(CharacterState.IDLE)

func set_stunned(stunned: bool) -> void:
	if stunned:
		_end_attack()
	super.set_stunned(stunned)

func begin_encounter_return() -> void:
	_end_attack()
	super.begin_encounter_return()

func clear_distance(direction: Vector2, distance: float) -> float:
	var ray := PhysicsRayQueryParameters2D.create(global_position, global_position + direction * distance, Constants.LAYER_WORLD)
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	return distance if hit.is_empty() else global_position.distance_to(hit.position)
