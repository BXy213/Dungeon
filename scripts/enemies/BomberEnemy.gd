extends "res://scripts/EnemyCharacter.gd"
class_name BomberEnemy

const BOMBER_TEXTURE = preload("res://art/enemies/enemy_bomber.png")

const FUSE_DURATION := 0.7
var fuse: FieldArt
var fuse_time := 0.0

## ========== 自爆兵特有属性 ==========

# 爆炸相关
var explosion_radius: float = 100.0  # 爆炸范围
var explosion_damage_multiplier: float = 2.0  # 爆炸伤害倍率（基于攻击力）
var chase_speed_boost: float = 1.3  # 追击时速度提升

# AI相关
var current_target: Node = null
var detection_range: float = 400.0
var detonate_range: float = 80.0  # 引爆距离

## ========== 静态创建方法 ==========

func _init():
	super._init()
	
	# 设置自爆兵属性
	character_name = "自爆兵"
	max_health = 60  # 血量较低
	health = max_health  # ✅ 修复：初始血量应等于最大血量
	base_speed = 55.0
	base_attack_damage = 15  # 爆炸伤害会更高
	attack_range = 80.0  # 近身引爆
	attack_cooldown = 999.0  # 不使用普通攻击
	experience_reward = 40
	
	# 更新当前属性
	current_speed = base_speed
	current_attack_damage = base_attack_damage

func _ready():
	super._ready()
	
	print("💣 自爆兵 _ready() 被调用，位置: ", global_position)
	
	# 确保节点已创建
	var existing_sprite = get_node_or_null("Sprite2D")
	if existing_sprite == null:
		setup_enemy_nodes()
	
	# 定期查找目标
	var target_timer = Timer.new()
	target_timer.wait_time = 0.3
	target_timer.timeout.connect(_find_target)
	target_timer.autostart = true
	add_child(target_timer)
	
	print("💣 自爆兵 _ready() 完成")

func setup_enemy_nodes() -> void:
	"""创建自爆兵节点"""
	print("🔨 自爆兵正在创建节点...")
	
	# 创建Sprite2D节点（发光效果）
	var bomber_sprite = Sprite2D.new()
	bomber_sprite.name = "Sprite2D"
	bomber_sprite.texture = BOMBER_TEXTURE
	bomber_sprite.modulate = Color.WHITE
	bomber_sprite.scale = Vector2.ONE
	add_child(bomber_sprite)
	sprite = bomber_sprite
	print("  ✓ Sprite2D已创建")
	
	# 创建CollisionShape2D节点
	var collision_shape = CollisionShape2D.new()
	collision_shape.name = "CollisionShape2D"
	var shape = RectangleShape2D.new()
	shape.size = Vector2(14, 14)
	collision_shape.shape = shape
	add_child(collision_shape)
	
	# 创建血条
	create_health_bar()
	print("  ✓ 血条已创建")
	
	print("💣 自爆兵节点创建完成")

func setup_visuals() -> void:
	"""设置自爆兵视觉效果"""
	# ✅ 修复：确保贴图颜色正确设置（即使Sprite2D预先存在）
	var bomber_sprite = get_node_or_null("Sprite2D")
	if bomber_sprite:
		bomber_sprite.texture = BOMBER_TEXTURE
		bomber_sprite.modulate = Color.WHITE
		bomber_sprite.scale = Vector2.ONE
		sprite = bomber_sprite
		print("  ✓ 自爆兵贴图已设置, visible: ", bomber_sprite.visible, ", scale: ", bomber_sprite.scale)

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not can_process_enemy_ai() or not is_instance_valid(current_target) or current_target.is_dead:
		_cancel_fuse()
		return
	velocity = Vector2.ZERO
	if fuse:
		fuse_time += delta
		var progress := minf(fuse_time / FUSE_DURATION, 1.0)
		fuse.global_position = global_position
		fuse.sample_warning(fuse_time)
		foot_ring.set_charge(progress)
		sprite.self_modulate = Color.WHITE.lerp(Color("ff4938"), absf(sin(progress * PI * (2 + progress * 3))))
		if progress >= 1:
			_detonate()
	elif get_distance_to(current_target) <= detonate_range:
		fuse = FieldArt.play(self, global_position, &"fuse", explosion_radius, FUSE_DURATION)
		current_target.character_died.connect(_cancel_fuse.unbind(1))
	else:
		execute_chase_behavior()

func _cancel_fuse() -> void:
	if fuse:
		if is_instance_valid(current_target) and current_target.character_died.is_connected(_cancel_fuse.unbind(1)):
			current_target.character_died.disconnect(_cancel_fuse.unbind(1))
		fuse.queue_free()
		fuse = null
		fuse_time = 0
		foot_ring.set_charge(0)
		sprite.self_modulate = Color.WHITE

func set_stunned(stunned: bool) -> void:
	if stunned:
		_cancel_fuse()
	super.set_stunned(stunned)

func begin_encounter_return() -> void:
	_cancel_fuse()
	super.begin_encounter_return()

func _find_target() -> void:
	if not can_process_enemy_ai() or fuse:
		return
	var player := get_tree().get_first_node_in_group(Constants.GROUP_PLAYERS) as CharacterBase
	if player and not player.is_dead and get_distance_to(player) <= detection_range:
		current_target = player

func _detonate() -> void:
	"""引爆自己"""
	if is_dead:
		return
	
	is_dead = true
	var damage := int(current_attack_damage * explosion_damage_multiplier)
	_cancel_fuse()
	FieldArt.play(self, global_position, &"impact", explosion_radius, 0.5)
	var player = get_tree().get_first_node_in_group(Constants.GROUP_PLAYERS)
	if player and not player.is_dead and global_position.distance_to(player.global_position) <= explosion_radius:
		player.take_damage(damage, self)
	character_died.emit(self)
	queue_free()

func die() -> void:
	_detonate()

func execute_chase_behavior() -> void:
	"""快速冲向目标"""
	if current_target:
		# 使用智能寻路（带速度加成）
		navigate_to_target(current_target.global_position)
		velocity = velocity * chase_speed_boost  # 应用追击速度加成
		move_and_slide()

## ========== 辅助方法 ==========

func get_ai_description() -> String:
	"""获取AI描述"""
	return "自爆兵AI - 冲向玩家并引爆"
