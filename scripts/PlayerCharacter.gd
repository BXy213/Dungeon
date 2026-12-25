extends "res://scripts/CharacterBase.gd"

const Constants = preload("res://scripts/core/GameConstants.gd")

# 🎮 玩家角色类 - 基于新架构的玩家实现

const WALK_FRAME_COUNT = 4
const WALK_ANIMATION_FPS = 8.0
const WALK_DIRECTION_DOWN = 0
const WALK_DIRECTION_LEFT = 1
const WALK_DIRECTION_UP = 2
const WALK_DIRECTION_RIGHT = 3
const WALK_IDLE_FRAME = 0

## ========== 玩家特有属性 ==========

@export var experience: int = 0
@export var level: int = 1
const EXPERIENCE_PER_LEVEL := 150

# 输入相关
var input_enabled: bool = true

# 技能系统
var state_manager: PlayerStateManager  # 状态管理器

@onready var player_sprite: Sprite2D = $Sprite2D

# traveler_walk.png has one row per direction, four poses across.
var walk_frame_index: int = WALK_IDLE_FRAME
var walk_frame_timer: float = 0.0
var facing_direction: int = WALK_DIRECTION_DOWN

## ========== 信号 ==========

signal player_leveled_up(new_level: int)

## ========== 初始化 ==========

func _init():
	# 设置玩家角色基础属性
	character_type = CharacterType.PLAYER
	character_name = "玩家"
	is_controllable = true
	
	# 玩家属性
	max_health = 150
	health = max_health
	max_mana = 100
	mana = max_mana
	base_speed = 200.0
	base_attack_damage = 25
	attack_range = 400.0
	attack_cooldown = 0.8
	mana_regen_rate = 5.0

func post_ready_setup() -> void:
	"""玩家特有的初始化"""
	super.post_ready_setup()
	
	setup_walk_sprite()
	buff_system.buff_applied.connect(_show_buff_art)
	
	# 初始化状态管理器
	setup_state_manager()
	
	# 将玩家加入角色组
	add_to_group(Constants.GROUP_CHARACTERS)
	add_to_group(Constants.GROUP_PLAYERS)
	
	DebugLog.debug(["🎮 玩家角色初始化完成"], DebugLog.CATEGORY_PLAYER)

func setup_walk_sprite() -> void:
	if not player_sprite:
		return

	player_sprite.hframes = WALK_FRAME_COUNT
	player_sprite.vframes = WALK_FRAME_COUNT
	player_sprite.frame_coords = Vector2i(WALK_IDLE_FRAME, facing_direction)

func _draw() -> void:
	draw_set_transform(Vector2(0, 21), 0, Vector2(1, .38))
	draw_circle(Vector2.ZERO, 25, Color("25405280"))
	draw_arc(Vector2.ZERO, 25, 0, TAU, 48, Color("284a5d"), 4, true)
	draw_arc(Vector2.ZERO, 25, 0, TAU, 48, Color("83f4eb"), 2, true)

# The death panel pauses immediately. Avoid starting a shrink/fade tween that
# would run on the newly respawned traveler when the panel closes.
func play_death_effect() -> void:
	modulate = Color("c5c6d0")

func setup_state_manager() -> void:
	"""设置玩家状态管理器"""
	# 直接使用preload，在编译时检查，导出后也能正常工作
	state_manager = PlayerStateManager.new(self)
	state_manager.name = Constants.NODE_STATE_MANAGER
	add_child(state_manager)
	DebugLog.debug(["✅ PlayerStateManager初始化完成"], DebugLog.CATEGORY_PLAYER)

## ========== 输入处理 ==========

func _input(event: InputEvent) -> void:
	if not input_enabled or is_dead or is_stunned:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		state_manager.handle_escape_key()
		return
	for slot in range(4):
		if event.is_action_pressed("skill_%d" % (slot + 1)):
			state_manager.handle_skill_key_input(slot)
			return
	if event is InputEventMouseButton and event.pressed:
		var target := get_global_mouse_position()
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				state_manager.handle_left_click(target)
			MOUSE_BUTTON_RIGHT:
				if not state_manager.handle_right_click(target):
					perform_attack(target)

## ========== 移动系统重写 ==========

func handle_movement(_delta: float) -> void:
	"""处理玩家移动"""
	if not input_enabled:
		return
	
	# 获取输入
	var input_vector = Vector2.ZERO
	input_vector.x = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	input_vector.y = Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
	
	# 标准化输入
	input_vector = input_vector.normalized()
	
	# 应用移动
	velocity = input_vector * current_speed
	update_walk_animation(_delta, input_vector)
	
	# 更新状态
	if velocity.length() > 0:
		change_state(CharacterState.MOVING)
	else:
		change_state(CharacterState.IDLE)

func update_walk_animation(delta: float, input_vector: Vector2) -> void:
	if not player_sprite:
		return

	if input_vector == Vector2.ZERO:
		walk_frame_timer = 0.0
		walk_frame_index = WALK_IDLE_FRAME
		player_sprite.flip_h = false
		player_sprite.frame_coords = Vector2i(WALK_IDLE_FRAME, facing_direction)
		return

	update_facing_direction(input_vector)
	walk_frame_timer += delta

	var frame_time = 1.0 / WALK_ANIMATION_FPS
	while walk_frame_timer >= frame_time:
		walk_frame_timer -= frame_time
		walk_frame_index = (walk_frame_index + 1) % WALK_FRAME_COUNT

	player_sprite.frame_coords = Vector2i(walk_frame_index, facing_direction)
	player_sprite.flip_h = walk_frame_index == 3 and facing_direction in [WALK_DIRECTION_UP, WALK_DIRECTION_DOWN]

func update_facing_direction(input_vector: Vector2) -> void:
	if abs(input_vector.x) > abs(input_vector.y):
		if input_vector.x < 0:
			facing_direction = WALK_DIRECTION_LEFT
		else:
			facing_direction = WALK_DIRECTION_RIGHT
	else:
		if input_vector.y < 0:
			facing_direction = WALK_DIRECTION_UP
		else:
			facing_direction = WALK_DIRECTION_DOWN

## ========== 攻击系统重写 ==========

func execute_attack(target_position: Vector2, _target: Node = null) -> void:
	"""执行玩家普攻"""
	DebugLog.debug(["⚔️ 玩家执行普攻到: ", target_position], DebugLog.CATEGORY_COMBAT)
	
	# 创建普攻弹道
	create_basic_attack_projectile(target_position)
	
	# 改变状态
	change_state(CharacterState.ATTACKING)
	
	# 短暂攻击状态后返回空闲
	await get_tree().create_timer(0.3, false).timeout
	change_state(CharacterState.IDLE)

func create_basic_attack_projectile(target_pos: Vector2) -> void:
	"""创建普攻弹道"""
	var projectile_scene = load(Constants.SCENE_SKILL_EFFECT) as PackedScene
	var projectile = projectile_scene.instantiate()
	
	# 设置弹道属性
	projectile.position = position
	projectile.skill_type = "projectile"
	projectile.visual_id = &"basic"
	projectile.damage = current_attack_damage
	projectile.speed = 500
	projectile.max_distance = attack_range
	projectile.life_time = 3.0
	projectile.collision_layer = Constants.LAYER_PLAYER_PROJECTILE
	projectile.collision_mask = Constants.MASK_WORLD_AND_ENEMIES
	projectile.source = self  # 设置伤害来源为玩家
	
	# 计算方向
	var direction = (target_pos - position).normalized()
	projectile.direction = direction
	
	# 添加到场景
	var skill_effects = get_tree().current_scene.get_node_or_null(Constants.NODE_SKILL_EFFECTS)
	if skill_effects:
		skill_effects.add_child(projectile)
	else:
		get_tree().current_scene.add_child(projectile)
	
	# ✅ 在设置完所有属性并添加到场景后初始化
	projectile.initialize()

func _show_buff_art(buff: BuffSystem.BuffInstance) -> void:
	if buff.buff_type == BuffSystem.BuffType.DAMAGE_BOOST:
		CombatFX.show_embers(self)
	else:
		BuffArt.attach(self, buff)

var _recoil: Tween

func show_release(direction: Vector2) -> void:
	if direction.is_zero_approx():
		return
	if velocity.is_zero_approx():
		update_facing_direction(direction)
		update_walk_animation(0, Vector2.ZERO)
	if _recoil:
		_recoil.kill()
	_recoil = create_tween()
	_recoil.tween_property(player_sprite, "offset", -direction * 15.0, 0.045)
	_recoil.tween_property(player_sprite, "offset", Vector2.ZERO, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func gain_experience(amount: int) -> void:
	if amount <= 0:
		return
	experience += amount
	if experience < EXPERIENCE_PER_LEVEL:
		return
	while experience >= EXPERIENCE_PER_LEVEL:
		experience -= EXPERIENCE_PER_LEVEL
		level += 1
		max_health += 20
		max_mana += 15
		health = max_health
		mana = max_mana
		player_leveled_up.emit(level)
	show_level_up_effect()

func show_level_up_effect() -> void:
	"""显示升级特效"""
	var level_up_tween = create_tween()
	level_up_tween.parallel().tween_property(self, "modulate", Color.GOLD, 0.3)
	level_up_tween.parallel().tween_property(self, "scale", Vector2(1.2, 1.2), 0.3)
	level_up_tween.tween_property(self, "modulate", Color.WHITE, 0.3)
	level_up_tween.tween_property(self, "scale", Vector2.ONE, 0.3)

func respawn() -> void:
	super.respawn()
	input_enabled = true
	get_tree().current_scene.get_node(Constants.NODE_WORLD_MANAGER).respawn_player()

## ========== 调试方法 ==========

func get_debug_info() -> Dictionary:
	"""获取调试信息"""
	return {
		"health": str(health) + "/" + str(max_health),
		"mana": str(mana) + "/" + str(max_mana),
		"level": level,
		"experience": experience,
		"state": CharacterState.keys()[current_state],
		"buffs_count": buff_system.active_buffs.size() if buff_system else 0,
		"position": global_position,
		"velocity": velocity
	}
