extends Node

@export var enable_verbose_logs := false
@export_enum("debug", "info", "warning", "error") var verbose_log_level := "debug"

@onready var player = $"../Player"
@onready var skills = $"../Player/SkillManager"
@onready var world = $"../WorldManager"
@onready var panel: Control = $"../UI/RunPanel"
@onready var content := panel.get_node("Center/Panel/Content")
@onready var choices: VBoxContainer = content.get_node("Choices")
@onready var actions: HBoxContainer = content.get_node("Actions")

var total_damage_dealt := 0
var pending_choices := 0
var victory := false

func _enter_tree() -> void:
	DebugLog.configure(enable_verbose_logs, DebugLog.level_from_name(verbose_log_level))

func _ready() -> void:
	var style := UIStyleFactory.create_panel_style(Color("17221f"), Color("ad965c"), 2, 8)
	style.set_content_margin_all(24)
	content.get_parent().add_theme_stylebox_override("panel", style)
	player.player_leveled_up.connect(_on_level_up)
	player.character_died.connect(_on_player_died)
	world.final_objective_cleared.connect(_on_victory)

func record_damage(damage: int) -> void:
	total_damage_dealt += damage

func _show_panel(title: String, message: String, choosing := false) -> void:
	get_tree().paused = true
	content.get_node("Title").text = title
	content.get_node("Message").text = message
	actions.visible = not choosing
	actions.get_node("Continue").visible = not victory
	choices.visible = choosing
	panel.show()

func pause_game() -> void:
	if not get_tree().paused:
		_show_panel("游戏暂停", "等级 %d    击杀 %d" % [player.level, world.enemies_killed])

func _on_player_died(_player: CharacterBase) -> void:
	if not victory:
		_show_panel("你已倒下", "继续游戏后从安全营地复活")

func _on_victory() -> void:
	victory = true
	pending_choices = 0
	_show_panel("胜利", "等级 %d    击杀 %d    造成伤害 %d" % [player.level, world.enemies_killed, total_damage_dealt])

func _on_level_up(_level: int) -> void:
	if victory:
		return
	pending_choices += 1
	# Resolve all kills and the final objective before showing this frame's choices.
	if pending_choices == 1:
		_offer_skills.call_deferred()

func _offer_skills() -> void:
	if pending_choices == 0 or panel.visible:
		return
	var options: Array[SkillBase] = skills.roll_choices()
	if options.is_empty():
		pending_choices = 0
		return
	var level: int = player.level - pending_choices + 1
	_show_panel("等级 %d" % level, "选择一个新技能", true)
	for skill in options:
		var button := Button.new()
		button.custom_minimum_size = Vector2(460, 72)
		button.text = "%s    %d MP    %.1f 秒冷却\n%s" % [skill.skill_name, skill.mana_cost, skill.cooldown, skill.description]
		button.add_theme_color_override("font_color", skill.skill_color.lightened(0.55))
		button.pressed.connect(_learn_skill.bind(skill))
		choices.add_child(button)

func _learn_skill(skill: SkillBase) -> void:
	if not choices.is_visible_in_tree():
		return
	for button in choices.get_children():
		choices.remove_child(button)
		button.queue_free()
	skills.learn_skill(skill)
	pending_choices -= 1
	continue_game()

func continue_game() -> void:
	if victory:
		return
	if player.is_dead:
		player.respawn()
	panel.hide()
	get_tree().paused = false
	_offer_skills()

func restart_game() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func return_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://Scenes/MainScene.tscn")
