class_name MeteorSkill
extends SkillBase

# 💥 陨石术 - AOE技能

# 可配置参数
@export var damage_multiplier: float = 2.5  # 伤害倍率（基于玩家攻击力）

func _init(p_player: Node = null, p_skill_manager: Node = null):
	super._init(p_player, p_skill_manager)
	
	# 设置技能属性
	skill_id = "meteor"
	skill_name = "陨石术"
	cooldown = 8.0
	mana_cost = 40
	max_range = 400.0  # 400像素射程限制
	skill_radius = 150.0  # 150像素AOE范围
	skill_color = Color.ORANGE
	description = "陨石在 0.42 秒后落地，对落点范围内的敌人造成伤害"
	cast_type = SkillCastType.TARGET_AREA

func execute_skill_effect(target_position: Vector2, _target_node: Node) -> void:
	"""执行陨石术效果"""
	print("💥 释放陨石术到: ", target_position)
	
	# 计算技能伤害（基于玩家攻击力）
	var player_attack = get_player_attack()
	var skill_damage = int(player_attack * damage_multiplier)
	
	# 创建爆炸效果
	var fall_time := 0.42
	FieldArt.play(player, target_position, &"meteor", skill_radius, fall_time)
	await player.get_tree().create_timer(fall_time, false).timeout
	if not is_instance_valid(player) or not player.is_inside_tree():
		return
	FieldArt.play(player, target_position, &"impact", skill_radius, 0.55)
	
	# 对范围内敌人造成伤害
	var enemies = find_enemies_in_area(target_position, skill_radius)
	var hit_count = 0
	
	for enemy in enemies:
		if enemy.has_method("take_damage"):
			enemy.take_damage(skill_damage, player)
			hit_count += 1
	
	print("  💥 陨石术伤害: ", player_attack, " × ", damage_multiplier, " = ", skill_damage, ", 命中 ", hit_count, " 个敌人")

func get_skill_indicator_info() -> Dictionary:
	var info = super.get_skill_indicator_info()
	info["type"] = "aoe"
	return info
