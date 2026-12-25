extends "res://scripts/EnemyCharacter.gd"
class_name BossEnemy

const BOSS_TEXTURE = preload("res://art/enemies/enemy_boss.png")
# 👑 BOSS - 保持距离，召唤小兵，战术移动

## ========== BOSS特有属性 ==========

# 距离管理属性
var preferred_distance: float = 150.0  # BOSS偏好的攻击距离
var min_distance: float = 120.0  # 最小保持距离
var max_distance: float = 200.0  # 最大攻击距离

# 召唤技能属性
var summon_cooldown: float = 15.0  # 召唤技能冷却时间（秒）
var summon_remaining := 0.0
var encounter_summon_index := 0

const BLAST_RADIUS := 110.0
const BLAST_DELAY := 0.90
var second_phase := false
var next_blast := false
var warning: FieldArt
var cast_time := 0.0
var blast_center := Vector2.ZERO

# 战术移动属性
var move_timer: float = 0.0
var move_direction: Vector2 = Vector2.ZERO

# AI行为属性
var current_target: Node = null
var detection_range: float = 500.0
var lose_target_distance: float = 600.0

## ========== 初始化方法 ==========

func _init():
	super._init()
	
	# 设置BOSS属性
	character_name = "BOSS"
	max_health = 500
	health = max_health
	base_speed = 50.0  # 移动较慢
	base_attack_damage = 25
	attack_range = 500.0
	attack_cooldown = 2.5
	experience_reward = 200
	
	# 更新当前属性
	current_speed = base_speed
	current_attack_damage = base_attack_damage
	

func _ready():
	super._ready()
	character_died.connect(_cancel_blast.unbind(1))
	
	print("👑 BOSS _ready() 被调用，位置: ", global_position)
	
	# 确保节点已创建
	if get_node_or_null("Sprite2D") == null:
		setup_enemy_nodes()
	
	# 定期查找目标
	var target_timer = Timer.new()
	target_timer.wait_time = 1.0
	target_timer.timeout.connect(_find_target)
	target_timer.autostart = true
	add_child(target_timer)
	
	print("👑 BOSS _ready() 完成")

## ========== 节点设置方法 ==========

func setup_enemy_nodes() -> void:
	"""创建敌人必要的子节点"""
	print("🔨 BOSS正在创建节点...")
	
	# 创建Sprite2D节点
	var boss_sprite = Sprite2D.new()
	boss_sprite.name = "Sprite2D"
	boss_sprite.texture = BOSS_TEXTURE
	boss_sprite.modulate = Color.WHITE
	boss_sprite.scale = Vector2.ONE
	add_child(boss_sprite)
	sprite = boss_sprite
	print("  ✓ Sprite2D已创建")
	
	# 创建CollisionShape2D节点
	var collision_shape = CollisionShape2D.new()
	collision_shape.name = "CollisionShape2D"
	var shape = RectangleShape2D.new()
	shape.size = Vector2(28.8, 28.8)  # 0.72 * 40
	collision_shape.shape = shape
	add_child(collision_shape)
	
	# 创建血条
	create_health_bar()
	print("  ✓ 血条已创建")
	
	print("👑 BOSS节点创建完成")

func setup_visuals() -> void:
	"""设置BOSS视觉效果"""
	var boss_sprite = get_node_or_null("Sprite2D")
	if boss_sprite:
		boss_sprite.texture = BOSS_TEXTURE
		boss_sprite.modulate = Color.WHITE
		boss_sprite.scale = Vector2.ONE
		sprite = boss_sprite
		print("  ✓ BOSS贴图已设置")

func setup_collision_size() -> void:
	"""设置碰撞盒大小"""
	var collision_shape = get_node_or_null("CollisionShape2D")
	if not collision_shape or not collision_shape.shape:
		return
	
	var base_size = Vector2(40, 40)
	var scale_factor = Vector2(0.72, 0.72)
	
	if collision_shape.shape is CircleShape2D:
		var circle_shape = collision_shape.shape as CircleShape2D
		circle_shape.radius = (base_size.x / 2.0) * scale_factor.x
	elif collision_shape.shape is RectangleShape2D:
		var rect_shape = collision_shape.shape as RectangleShape2D
		rect_shape.size = base_size * scale_factor

## ========== AI行为方法 ==========

func _find_target() -> void:
	if warning or not can_process_enemy_ai():
		return
	var player := get_tree().get_first_node_in_group(Constants.GROUP_PLAYERS) as CharacterBase
	if not player or player.is_dead or get_distance_to(player) > lose_target_distance:
		current_target = null
	elif get_distance_to(player) <= detection_range:
		current_target = player

func _process(delta: float) -> void:
	if not can_process_enemy_ai() or not is_instance_valid(current_target) or current_target.is_dead:
		return
	summon_remaining -= delta
	if summon_remaining <= 0 and not warning:
		summon_remaining = summon_cooldown
		FieldArt.play(self, global_position, &"summon", 105, 0.8)
		summon_minions()

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not can_process_enemy_ai() or not is_instance_valid(current_target) or current_target.is_dead:
		_cancel_blast()
		return
	velocity = Vector2.ZERO
	if not second_phase and health * 2 <= max_health:
		second_phase = true
		next_blast = true
		CombatFX.burst(self, global_position, &"boss_orb", Vector2.UP)
		FieldArt.play(self, global_position, &"summon", 76, 0.52)
	if warning:
		cast_time += delta
		warning.sample_warning(cast_time)
		foot_ring.set_charge(cast_time / BLAST_DELAY)
		if cast_time >= BLAST_DELAY:
			_cancel_blast()
			FieldArt.play(self, blast_center, &"boss_blast", BLAST_RADIUS, 0.50)
			if blast_center.distance_to(current_target.global_position) <= BLAST_RADIUS:
				current_target.take_damage(current_attack_damage, self)
		return
	var distance := get_distance_to(current_target)
	if distance >= min_distance and distance <= max_distance:
		if can_attack():
			perform_attack(current_target.global_position, current_target)
			if warning:
				return
		perform_tactical_movement()
	elif distance < min_distance:
		retreat_from_target()
	else:
		approach_target_slowly()
	move_and_slide()

func execute_attack(target_position: Vector2, target: Node = null) -> void:
	if second_phase and next_blast:
		next_blast = false
		blast_center = target_position
		warning = FieldArt.play(self, blast_center, &"boss_warning", BLAST_RADIUS, BLAST_DELAY)
		if is_instance_valid(current_target):
			current_target.character_died.connect(_cancel_blast.unbind(1))
	else:
		next_blast = second_phase
		super.execute_attack(target_position, target)

func _cancel_blast() -> void:
	if warning:
		if is_instance_valid(current_target) and current_target.character_died.is_connected(_cancel_blast.unbind(1)):
			current_target.character_died.disconnect(_cancel_blast.unbind(1))
		warning.queue_free()
		warning = null
		cast_time = 0.0
		foot_ring.set_charge(0)
		if current_state == CharacterState.ATTACKING:
			change_state(CharacterState.IDLE)

func set_stunned(stunned: bool) -> void:
	if stunned:
		_cancel_blast()
	super.set_stunned(stunned)

func begin_encounter_return() -> void:
	_cancel_blast()
	super.begin_encounter_return()

func approach_target_slowly() -> void:
	"""BOSS慢慢接近目标"""
	if not current_target:
		return
	
	var direction = (current_target.global_position - global_position).normalized()
	var target_pos = current_target.global_position - direction * preferred_distance
	move_towards(target_pos, 0.5)  # 较慢的移动速度

func retreat_from_target() -> void:
	"""BOSS从目标后退"""
	if not current_target:
		return
	
	var direction = (global_position - current_target.global_position).normalized()
	var retreat_pos = global_position + direction * 60
	move_towards(retreat_pos, 0.7)

func perform_tactical_movement() -> void:
	"""执行战术移动"""
	move_timer -= get_physics_process_delta_time()
	
	if move_timer <= 0.0:
		# 选择新的移动方向
		update_movement_direction()
		move_timer = randf_range(2.0, 4.0)  # 2-4秒后改变方向
	
	# 执行移动
	if move_direction != Vector2.ZERO:
		var move_pos = global_position + move_direction * 50
		# 确保不会离目标太远
		if current_target:
			var distance_to_target_from_move = move_pos.distance_to(current_target.global_position)
			if distance_to_target_from_move < max_distance * 1.2:
				move_towards(move_pos, 0.4)  # 缓慢移动

func update_movement_direction() -> void:
	"""更新移动方向"""
	if not current_target:
		return
	
	# 随机选择移动方向，但倾向于保持与目标的距离
	var to_target = (current_target.global_position - global_position).normalized()
	var perpendicular = Vector2(-to_target.y, to_target.x)
	
	# 70%概率左右移动，30%概率前后移动
	if randf() < 0.7:
		move_direction = perpendicular if randf() < 0.5 else -perpendicular
	else:
		move_direction = to_target if randf() < 0.5 else -to_target

## ========== 攻击方法 ==========

func set_projectile_appearance(projectile: Node) -> void:
	projectile.visual_id = &"boss_orb"
	projectile.speed = 400

func summon_minions() -> void:
	if not is_instance_valid(encounter_owner) or not can_process_enemy_ai():
		return
	encounter_summon_index += 1
	var types: Array[String] = ["elite_melee", "ranged_soldier", "ranged_soldier", "splitter"]
	encounter_owner.request_reinforcements(self, types, "summon_%d" % encounter_summon_index)

func should_retreat() -> bool:
	"""BOSS从不撤退"""
	return false

func get_ai_description() -> String:
	"""获取AI描述"""
	return "BOSS AI - 召唤小兵，半血后交替释放暗球和定点爆破"
