extends Control

@onready var player = $"../../Player"
@onready var skill_manager = $"../../Player/SkillManager"
@onready var game = $"../../GameManager"
@onready var skill_buttons := $BottomPanel/SkillBar.get_children()
@onready var status := $BottomPanel/StatusPanel
@onready var health_bar := $BottomPanel/StatusPanel/HealthBar/HealthFill
@onready var mana_bar := $BottomPanel/StatusPanel/ManaBar/ManaFill
@onready var exp_bar := $BottomPanel/StatusPanel/ExpBar/ExpFill

var world_hud := preload("res://scripts/world/WorldHUD.gd").new()
var skill_swap_panel := Panel.new()
var slots := VBoxContainer.new()
var library := GridContainer.new()
var ui_refresh_elapsed := 0.0

func _ready() -> void:
	for i in range(skill_buttons.size()):
		skill_buttons[i].pressed.connect(_on_skill_button_pressed.bind(i))
	skill_manager.skills_changed.connect(_on_skills_changed)
	create_skill_swap_ui()
	world_hud.world = $"../../WorldManager"
	world_hud.name = "WorldHUD"
	add_child(world_hud)
	$"../RunPanel".visibility_changed.connect(_refresh_hud)
	_on_skills_changed()
	update_player_status_ui()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_ESCAPE:
			if player.state_manager.is_selecting_skill():
				return
			if skill_swap_panel.visible:
				skill_swap_panel.hide()
			else:
				game.pause_game()
		KEY_B:
			_toggle_skill_swap()
		_:
			return
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	ui_refresh_elapsed += delta
	if ui_refresh_elapsed >= 0.1:
		ui_refresh_elapsed = 0.0
		_refresh_hud()

func _refresh_hud() -> void:
	update_skill_ui()
	update_player_status_ui()
	world_hud.refresh()

func _on_skill_button_pressed(slot: int) -> void:
	player.state_manager.handle_skill_key_input(slot)

func _on_skills_changed() -> void:
	for i in range(skill_buttons.size()):
		var skill: SkillBase = skill_manager.get_skill_instance(i)
		var button: Button = skill_buttons[i]
		button.get_node("Label").text = "%d. %s" % [i + 1, skill.skill_name if skill else "暂无技能"]
		button.modulate = skill.skill_color if skill else Color.GRAY
		button.get_node("ManaCostLabel").text = "%dMP" % skill.mana_cost if skill else ""
		button.tooltip_text = skill.description if skill else ""
	update_skill_ui()
	if skill_swap_panel.visible:
		refresh_skill_swap_panel()

func update_skill_ui() -> void:
	for i in range(skill_buttons.size()):
		var skill: SkillBase = skill_manager.get_skill_instance(i)
		var button: Button = skill_buttons[i]
		var remaining := skill.get_cooldown_remaining() if skill else 0.0
		var affordable: bool = skill != null and player.mana >= skill.mana_cost
		button.disabled = not affordable or remaining > 0
		button.get_node("CooldownLabel").text = "%.1fs" % remaining if remaining > 0 else ""
		button.get_node("ManaCostLabel").modulate = Color.WHITE if affordable else Color.RED
		var state := "normal"
		if remaining > 0:
			state = "cooldown"
		elif not affordable:
			state = "disabled"
		elif player.state_manager and player.state_manager.get_selected_skill_slot() == i:
			state = "ready"
		button.get_node("StateOverlay").set_skill_state(state)

func update_player_status_ui() -> void:
	var hp := clampf(float(player.health) / maxi(1, player.max_health), 0, 1)
	health_bar.scale.x = hp
	health_bar.color = Color("146e42") if hp > 0.6 else (Color("935d0d") if hp > 0.3 else Color("ac3030"))
	mana_bar.scale.x = clampf(float(player.mana) / maxi(1, player.max_mana), 0, 1)
	exp_bar.scale.x = float(player.experience) / player.EXPERIENCE_PER_LEVEL
	status.get_node("HealthBar/HealthLabel").text = "HP  %d / %d" % [player.health, player.max_health]
	status.get_node("ManaBar/ManaLabel").text = "MP  %d / %d" % [player.mana, player.max_mana]
	status.get_node("ExpBar/ExpLabel").text = "EXP  %d / %d" % [player.experience, player.EXPERIENCE_PER_LEVEL]
	status.get_node("LevelLabel").text = "等级 %d" % player.level
	status.get_node("PlayerStats/AttackLabel").text = "攻击 %d" % player.current_attack_damage
	status.get_node("PlayerStats/DefenseLabel").text = "防御 %d" % player.current_defense
	status.get_node("PlayerStats/SpeedLabel").text = "速度 %d" % player.current_speed

func create_skill_swap_ui() -> void:
	var toggle := Button.new()
	toggle.text = "技能\n调配"
	toggle.size = Vector2(60, 60)
	toggle.position = get_viewport_rect().size - Vector2(80, 80)
	toggle.pressed.connect(_toggle_skill_swap)
	add_child(toggle)

	skill_swap_panel.size = Vector2(600, 390)
	skill_swap_panel.position = (get_viewport_rect().size - skill_swap_panel.size) / 2
	skill_swap_panel.add_theme_stylebox_override("panel",
		UIStyleFactory.create_panel_style(Color("17221f"), Color("ad965c"), 2, 8))
	skill_swap_panel.hide()
	add_child(skill_swap_panel)

	var title := Label.new()
	title.text = "技能调配"
	title.position = Vector2(20, 16)
	title.add_theme_font_size_override("font_size", 22)
	skill_swap_panel.add_child(title)
	var close := Button.new()
	close.text = "关闭"
	close.position = Vector2(520, 16)
	close.pressed.connect(skill_swap_panel.hide)
	skill_swap_panel.add_child(close)

	slots.position = Vector2(20, 68)
	slots.size = Vector2(246, 300)
	skill_swap_panel.add_child(slots)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(284, 68)
	scroll.size = Vector2(296, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	skill_swap_panel.add_child(scroll)
	library.columns = 2
	scroll.add_child(library)

func _toggle_skill_swap() -> void:
	skill_swap_panel.visible = not skill_swap_panel.visible
	if skill_swap_panel.visible:
		refresh_skill_swap_panel()

func refresh_skill_swap_panel() -> void:
	for container in [slots, library]:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()
	for i in range(skill_buttons.size()):
		var skill: SkillBase = skill_manager.get_skill_instance(i)
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = 62
		slots.add_child(row)
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.text = "%d. %s" % [i + 1, skill.skill_name if skill else "空技能槽"]
		row.add_child(label)
		if skill:
			label.text += "\n%d MP    %.1f 秒冷却" % [skill.mana_cost, skill.cooldown]
			var remove := Button.new()
			remove.text = "卸下"
			remove.pressed.connect(_equip.bind(i, null))
			row.add_child(remove)

	var free_slot: int = skill_manager.active_skills.find(null)
	for skill: SkillBase in skill_manager.owned_skills.values():
		var button := Button.new()
		button.custom_minimum_size = Vector2(133, 62)
		button.text = "%s\n%d MP   %.1f s" % [skill.skill_name, skill.mana_cost, skill.cooldown]
		button.tooltip_text = skill.description
		button.disabled = skill in skill_manager.active_skills
		button.pressed.connect(_equip.bind(maxi(0, free_slot), skill))
		library.add_child(button)

func _equip(slot: int, skill: SkillBase) -> void:
	player.state_manager.cancel_skill_selection()
	skill_manager.swap_skill(slot, skill)
