extends SceneTree

var failed := false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://Scenes/WorldTestScene.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in range(12):
		await process_frame
	var player: Node2D = scene.get_node("Player")
	var world: Node = scene.get_node("WorldManager")
	var camera: Camera2D = player.get_node("Camera2D")
	player.set_physics_process(false)
	world.set_physics_process(false)
	await _capture("spawn")
	player.global_position = Vector2(1510, 2600)
	world.encounters[0].update_encounter(player, 0.1)
	camera.reset_smoothing()
	await create_timer(0.7).timeout
	await _capture("encounter")
	for enemy in world.encounters[0].enemies.values().duplicate():
		enemy.take_damage(enemy.health + enemy.current_defense, player)
	await _capture("level-up")
	var game := scene.get_node("GameManager")
	var first: Button = game.choices.get_child(0)
	_click(first)
	await process_frame
	if paused or player.get_node("SkillManager").owned_skills.size() != 1:
		push_error("Clicking the first skill did not resume the run.")
		quit(1)
		return
	var skills := player.get_node("SkillManager")
	for id in SkillRegistry.get_skill_ids():
		skills.learn_skill(SkillRegistry.create_skill(id, player, skills))
	await create_timer(1.6).timeout # Let the last damage labels fade before the UI captures.
	var ui := scene.get_node("UI/UIManager")
	ui._toggle_skill_swap()
	await _capture("library")
	ui._toggle_skill_swap()
	player.global_position = Vector2(1340, 2380)
	player.update_walk_animation(.125, Vector2.RIGHT)
	camera.reset_smoothing()
	await create_timer(.65).timeout
	await _capture("ruins")
	var meteor: SkillBase = skills.owned_skills["meteor"]
	if meteor not in skills.active_skills:
		skills.swap_skill(3, meteor)
	var index: int = skills.active_skills.find(meteor)
	_click(ui.skill_buttons[index])
	await process_frame
	ui.update_skill_ui()
	var indicator: Node2D = scene.get_node("SkillIndicator")
	if not player.state_manager.is_selecting_skill() or not ui.skill_buttons[index].selected or not indicator.visible:
		push_error("The equipped skill did not enter targeting mode.")
		failed = true
	# Keep the preview independent of the desktop cursor without moving the mouse.
	indicator.set_process(false)
	indicator.global_position = player.global_position + Vector2(238, 42)
	indicator.queue_redraw()
	await _capture("aim")
	player.state_manager.cancel_skill_selection()
	game.pause_game()
	await _capture("pause")
	game.continue_game()
	player.global_position = WorldLayout.MAP_SIZE * 0.5
	camera.limit_left = -10000
	camera.limit_top = -10000
	camera.limit_right = 10000
	camera.limit_bottom = 10000
	camera.zoom = Vector2.ONE * 0.21
	camera.reset_smoothing()
	ui.hide()
	await _capture("overview")
	await _capture_enemy_rings(player, camera)
	game.return_to_main_menu()
	await scene_changed
	await _capture("menu")
	current_scene.get_node("VBoxContainer/HelpButton").pressed.emit()
	await scene_changed
	await _capture("help")
	current_scene.get_node("ScrollContainer/VBoxContainer/BackButton").pressed.emit()
	await scene_changed
	current_scene.queue_free()
	await process_frame
	quit(1 if failed else 0)

func _capture_enemy_rings(player: Node2D, camera: Camera2D) -> void:
	# Pause the roster on the south road so AI, poison and attacks cannot move it.
	const Buff := BuffSystem.BuffType
	var roster := {
		"melee_soldier": [], "ranged_soldier": [Buff.SLOW],
		"splitter": [Buff.POISON], "bomber": [Buff.STUN],
		"mini_splitter": [Buff.SLOW, Buff.POISON], "healer": [Buff.SILENCE],
		"elite_melee": [Buff.SHIELD], "boss": [Buff.STUN, Buff.SLOW, Buff.POISON],
	}
	player.global_position = Vector2(1210, 2655)
	camera.zoom = Vector2.ONE * 2.5
	camera.position_smoothing_enabled = false
	camera.reset_smoothing()
	player.hide()
	current_scene.get_node("UI").hide()
	await process_frame
	camera.force_update_scroll()
	if camera.get_screen_center_position().distance_to(player.global_position) > 2:
		push_error("Enemy ring preview is outside the camera center.")
		failed = true
	paused = true
	var enemies: Array[EnemyCharacter] = []
	for id in roster:
		var enemy := EnemyFactory.create_enemy(id)
		var i := enemies.size()
		enemy.position = player.global_position + Vector2((i % 4 - 1.5) * 118, -58 if i < 4 else 58)
		current_scene.add_child(enemy)
		enemies.append(enemy)
		for type in roster[id]:
			enemy.buff_system.apply_buff(type, 5.0, 0.3, player)
	await _capture("enemy-status")
	# Compare against the player ring at gameplay scale with overlapping sprites.
	player.show()
	camera.zoom = Vector2.ONE
	camera.force_update_scroll()
	enemies[0].begin_encounter_return()
	for i in range(enemies.size()):
		var offset := Vector2(65 + i % 4 * 58, -56) if i < 4 else Vector2(94 + i % 4 * 58, 5)
		enemies[i].position = player.global_position + offset
	await _capture("enemy-crowd")

func _click(button: Button) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = button.get_global_rect().get_center()
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)

func _capture(label: String) -> void:
	for i in range(5):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var folder := "res://.godot/world-qa"
	DirAccess.make_dir_recursive_absolute(folder)
	var path := "%s/%s-%dx%d.png" % [folder, label, image.get_width(), image.get_height()]
	if image.save_png(path) != OK:
		push_error("Cannot save " + path)
		failed = true
	var distinct: Dictionary = {}
	for y in range(0, image.get_height(), 16):
		for x in range(0, image.get_width(), 16):
			distinct[image.get_pixel(x, y).to_html()] = true
	print("VISUAL_CAPTURE %s sampled_colors=%d" % [path, distinct.size()])
	if distinct.size() < 30:
		push_error("Blank or incomplete world render.")
		failed = true
