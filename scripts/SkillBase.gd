class_name SkillBase
extends RefCounted

const Constants = preload("res://scripts/core/GameConstants.gd")

# 🎯 技能基类 - 所有技能的通用属性和接口

## 技能基础属性
@export var skill_id: String = ""
@export var skill_name: String = ""
@export var cooldown: float = 0.0
@export var mana_cost: int = 0
@export var max_range: float = 0.0  # 最大选择射程，0表示无限制
@export var skill_radius: float = 0.0  # 技能作用范围半径，0或负数表示无范围显示
@export var skill_color: Color = Color.WHITE
@export var icon_path: String = ""
@export var description: String = ""

## 技能行为类型
enum SkillCastType {
	AUTO_CAST,      # 自动释放（按键即释放）
	TARGET_GROUND,  # 目标地面点击
	TARGET_ENEMY,   # 目标敌人点击
	TARGET_AREA     # 目标区域选择
}

@export var cast_type: SkillCastType = SkillCastType.TARGET_GROUND

## 技能状态
var cooldown_timer: SceneTreeTimer

# 引用
var player: Node = null
var skill_manager: Node = null

func _init(p_player: Node = null, p_skill_manager: Node = null):
	player = p_player
	skill_manager = p_skill_manager

## ========== 核心接口 ==========
## 子类必须重写这些方法

func can_cast() -> bool:
	"""检查是否可以释放技能"""
	if not is_instance_valid(player) or not player.can_cast_skill():
		return false
	if get_cooldown_remaining() > 0.0:
		DebugLog.debug([skill_name, " 冷却中!"], DebugLog.CATEGORY_SKILL)
		return false
	
	if player.mana < mana_cost:
		DebugLog.info(["魔法值不足! ", skill_name, " 需要 ", mana_cost, " 点魔法"], DebugLog.CATEGORY_SKILL)
		return false
	
	return true

func on_skill_selected() -> void:
	"""技能被选中时调用（进入技能特定状态）"""
	DebugLog.debug(["选择技能: ", skill_name], DebugLog.CATEGORY_SKILL)
	# 子类重写实现特定逻辑

func on_skill_deselected() -> void:
	"""技能被取消选择时调用"""
	DebugLog.debug(["取消技能: ", skill_name], DebugLog.CATEGORY_SKILL)
	# 子类重写清理逻辑

func cast_skill(target_position: Vector2 = Vector2.ZERO, target_node: Node = null) -> bool:
	"""释放技能 - 子类重写实现具体效果"""
	if not can_cast():
		return false
	
	# 消耗魔法
	player.use_mana(mana_cost)
	
	if cooldown > 0:
		cooldown_timer = player.get_tree().create_timer(cooldown, false)
	
	# 子类实现具体效果
	execute_skill_effect(target_position, target_node)
	
	return true

func execute_skill_effect(_target_position: Vector2, _target_node: Node) -> void:
	"""执行技能效果 - 子类必须重写"""
	DebugLog.debug(["技能 ", skill_name, " 释放! (基类默认实现)"], DebugLog.CATEGORY_SKILL)

func get_skill_indicator_info() -> Dictionary:
	"""获取技能指示器信息 - 子类可重写自定义指示器"""
	return {
		"type": get_cast_type_string(),
		"color": skill_color,
		"range": max_range,
		"radius": skill_radius  # 通用的技能作用范围
	}

func get_cast_type_string() -> String:
	"""获取释放类型字符串"""
	match cast_type:
		SkillCastType.AUTO_CAST:
			return "auto"
		SkillCastType.TARGET_GROUND:
			return "ground"
		SkillCastType.TARGET_ENEMY:
			return "targeted"
		SkillCastType.TARGET_AREA:
			return "aoe"
		_:
			return "ground"

func get_cooldown_remaining() -> float:
	return maxf(0.0, cooldown_timer.time_left) if cooldown_timer else 0.0

## ========== 工具方法 ==========

func is_position_in_range(target_position: Vector2) -> bool:
	"""检查目标位置是否在射程内"""
	if max_range <= 0:
		return true  # 无射程限制
	
	if player:
		var distance = player.global_position.distance_to(target_position)
		return distance <= max_range
	
	return true

func get_player_attack(default_attack: int = 10) -> int:
	"""获取玩家当前攻击力，避免技能脚本重复做弱类型三元判断。"""
	if player and "current_attack_damage" in player:
		return int(player.current_attack_damage)
	return default_attack

func create_skill_effect(effect_type: String, position: Vector2) -> Node:
	"""创建技能效果节点
	
	⚠️ 重要：effect创建后不会立即添加到场景！
	调用者必须在设置完所有属性后调用 effect.initialize() 来完成初始化。
	"""
	var effect_scene = load(Constants.SCENE_SKILL_EFFECT) as PackedScene
	if not effect_scene:
		return null
	
	var effect = effect_scene.instantiate()
	effect.global_position = position
	effect.modulate = skill_color
	effect.skill_type = effect_type
	effect.visual_id = skill_id
	effect.source = player  # 设置技能来源为玩家
	
	# 添加到场景但延迟初始化
	var skill_effects = player.get_tree().current_scene.get_node_or_null(Constants.NODE_SKILL_EFFECTS)
	if skill_effects:
		skill_effects.add_child(effect)
	else:
		player.get_tree().current_scene.add_child(effect)
	
	return effect

func find_enemies_in_area(center: Vector2, radius: float) -> Array:
	var targets := []
	for enemy in player.get_tree().get_nodes_in_group(Constants.GROUP_ENEMIES):
		if enemy.is_targetable() and center.distance_to(enemy.global_position) <= radius:
			targets.append(enemy)
	return targets

func find_closest_enemy(position: Vector2, max_distance: float = 50.0, exclude: Array = []) -> Node:
	var closest_enemy: Node
	for enemy in player.get_tree().get_nodes_in_group(Constants.GROUP_ENEMIES):
		if enemy in exclude or not enemy.is_targetable():
			continue
		var distance := position.distance_to(enemy.global_position)
		if distance < max_distance:
			max_distance = distance
			closest_enemy = enemy
	return closest_enemy
