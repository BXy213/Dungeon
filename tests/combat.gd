extends SceneTree

# Run at 60 physics ticks per second. With a renderer, also save selected
# moments from the same attacks. Pass -- --record for the intervening frames.
const OUT := "res://.godot/world-qa/combat/"
const CENTER := Vector2(1130, 2620)
var scene: Node
var player: CharacterBase
var effects: Node
var checks := 0
var failures := 0
var recording := false
var frame := 0
var rendered := false

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func _step(ticks: int, still := "") -> void:
	for i in range(ticks):
		await physics_frame
		await process_frame
		if rendered and ((recording and frame % 2 == 0) or (still != "" and i == ticks - 1)):
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			if still != "" and i == ticks - 1:
				if image.save_png(OUT + still + ".png") != OK:
					failures += 1
			if recording and frame % 2 == 0:
				if image.save_png(OUT + "frame-%04d.png" % frame) != OK:
					failures += 1
		frame += 1

func _make_enemy(id: String, offset: Vector2) -> SoldierEnemy:
	var enemy := EnemyFactory.create_enemy(id) as SoldierEnemy
	enemy.position = CENTER + offset
	enemy.collision_layer = 4
	enemy.collision_mask = 3
	scene.add_child(enemy)
	return enemy

func _projectile(id: StringName) -> Area2D:
	for effect in effects.get_children():
		if effect is Area2D and effect.visual_id == id:
			return effect
	return null

func _run() -> void:
	rendered = DisplayServer.get_name() != "headless"
	if rendered:
		DirAccess.make_dir_recursive_absolute(OUT)
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	scene = load("res://Scenes/WorldTestScene.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await _step(5)
	player = scene.get_node("Player")
	player.set_physics_process(false)
	player.input_enabled = false
	player.global_position = CENTER - Vector2(62, 0)
	player.update_facing_direction(Vector2.RIGHT)
	player.update_walk_animation(0, Vector2.ZERO)
	effects = scene.get_node("SkillEffects")
	scene.get_node("WorldManager").set_physics_process(false)
	scene.get_node("UI").hide()
	var camera := Camera2D.new()
	camera.position = CENTER
	camera.zoom = Vector2.ONE * 2.0
	scene.add_child(camera)
	camera.make_current()
	await _step(4)
	recording = "--record" in OS.get_cmdline_user_args()
	frame = 0
	await _slash()
	await _archery()
	await _player_shots()
	print("COMBAT_FRAMES ", frame)
	recording = false
	await _interruptions()
	await _hit_and_cover()
	await _playtest_scene()
	print("COMBAT_TEST_RESULT checks=%d failures=%d" % [checks, failures])
	scene.queue_free()
	await _step(3)
	quit(1 if failures else 0)

func _slash() -> void:
	var enemy := _make_enemy("melee_soldier", Vector2(10, 0))
	await _step(6)
	var hp := player.health
	check(enemy.perform_attack(player.global_position, player), "soldier begins slash")
	await _step(20, "windup")
	check(enemy.warning.visible and enemy.warning.locked and player.health == hp, "locked warning precedes damage")
	check(enemy.warning.points == enemy.strike_sector(), "warning uses the contact polygon")
	await _step(10, "slash")
	check(player.health == hp - 12, "sword hits once at contact")
	check(effects.get_children().all(func(child): return not child is Area2D), "no melee projectile")
	await _step(19)
	check(player.health == hp - 12 and not enemy.pose.visible and not enemy.attack_ready, "recovery leaves cooldown in force")
	enemy.attack_ready = true
	enemy.perform_attack(player.global_position, player)
	await _step(13)
	for i in range(18):
		player.position.x -= player.current_speed / 60.0
		player.update_walk_animation(1.0 / 60, Vector2.LEFT)
		await _step(1)
	player.update_walk_animation(0, Vector2.ZERO)
	check(player.health == hp - 12, "backstep clears the slash")
	await _step(16)
	enemy.queue_free()
	await _step(2)

func _archery() -> void:
	player.update_facing_direction(Vector2.RIGHT)
	player.update_walk_animation(0, Vector2.ZERO)
	var enemy := _make_enemy("ranged_soldier", Vector2(115, 0))
	await _step(5)
	var hp := player.health
	enemy.perform_attack(player.global_position, player)
	await _step(10, "aim")
	check(not enemy.warning.locked and not _projectile(&"arrow"), "archer tracks before release")
	await _step(13, "draw")
	var locked := enemy.aim
	check(enemy.warning.locked and not _projectile(&"arrow"), "archer locks before release")
	for i in range(20):
		player.position.y += player.current_speed / 60.0
		player.update_walk_animation(1.0 / 60, Vector2.DOWN)
		await _step(1)
	player.update_walk_animation(0, Vector2.ZERO)
	var shot := _projectile(&"arrow")
	check(shot != null and shot.direction.is_equal_approx(locked) and shot.speed == 350, "released arrow respects lock")
	await _step(9, "arrow")
	check(shot != null and is_equal_approx(shot.rotation, locked.angle()), "arrow points along flight")
	await _step(35)
	check(player.health == hp, "side step avoids arrow")
	enemy.queue_free()
	await _step(2)

func _player_shots() -> void:
	player.global_position = CENTER - Vector2(120, 0)
	var enemy := _make_enemy("melee_soldier", Vector2(120, 0))
	enemy.max_health = 240
	enemy.health = 240
	enemy.set_physics_process(false)
	await _step(5)
	var skills := player.get_node("SkillManager")
	for id in [&"basic", &"fireball", &"ice_spike"]:
		var hp := enemy.health
		if id == &"basic":
			player.perform_attack(enemy.global_position)
		else:
			var skill: SkillBase = SkillRegistry.create_skill(id, player, skills)
			check(skill.cast_skill(enemy.global_position), "cast " + id)
		await _step(14, id)
		var shot := _projectile(id)
		check(shot != null and not shot.sprite.visible and shot.get_child(-1) is ProjectileArt, "dedicated art " + id)
		if id == &"fireball":
			check(player.has_node("FireEmbers") and player.current_attack_damage == 37, "fire bonus has caster aura")
		await _step(22 if id == &"fireball" else 16, id + "-hit")
		var expected := 25 if id == &"basic" else (55 if id == &"fireball" else 44)
		check(hp - enemy.health == expected and not _projectile(id), "single projectile damage " + id)
		if id == &"ice_spike":
			check(enemy.foot_ring.marks.has(BuffSystem.BuffType.SLOW), "ice applies slow ring")
		await _step(24)
	enemy.queue_free()
	await _step(4)
	player.buff_system.clear_all_buffs()
	await _step(2)
	check(not player.has_node("FireEmbers"), "removing bonus clears aura")

func _interruptions() -> void:
	player.position = CENTER
	var enemy := _make_enemy("ranged_soldier", Vector2(-120, 0))
	await _step(4)
	enemy.perform_attack(player.global_position, player)
	await _step(12)
	paused = true
	var time := enemy.attack_time
	await _step(36)
	check(enemy.attack_time == time and not _projectile(&"arrow"), "pause freezes windup")
	paused = false
	enemy.buff_system.apply_buff(BuffSystem.BuffType.STUN, 2, 1, player)
	await _step(38)
	check(enemy.attack_time < 0 and not enemy.warning.visible and not _projectile(&"arrow"), "stun cancels shot")
	enemy.buff_system.clear_all_buffs()
	enemy.attack_ready = true
	enemy.perform_attack(player.global_position, player)
	await _step(25)
	enemy.begin_encounter_return()
	await _step(15)
	check(not enemy.pose.visible and not _projectile(&"arrow"), "leash cancels shot")
	enemy.queue_free()
	var soldier := _make_enemy("melee_soldier", Vector2(-65, 0))
	await _step(4)
	var hp := player.health
	soldier.perform_attack(player.global_position, player)
	await _step(17)
	soldier.die()
	await _step(16)
	check(player.health == hp and not soldier.warning.visible, "death cancels the slash")

func _hit_and_cover() -> void:
	player.position = CENTER
	var hp := player.health
	var archer := _make_enemy("ranged_soldier", Vector2(-150, 0))
	await _step(4)
	archer.perform_attack(player.global_position, player)
	await _step(34)
	check(_projectile(&"arrow") != null, "archer releases one arrow after windup")
	archer.queue_free()
	await _step(25)
	check(player.health == hp - 10 and not _projectile(&"arrow"), "released arrow still hits after archer despawns")
	check(player.position == CENTER, "hit shake leaves player physics position intact")
	hp = player.health
	var soldier := _make_enemy("melee_soldier", Vector2(72, 0))
	await _step(4)
	soldier.perform_attack(player.global_position, player)
	await _step(14)
	# A wall between the soldier and target blocks a locked attack.
	var wall := StaticBody2D.new()
	var collider := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(8, 140)
	collider.shape = box
	wall.add_child(collider)
	wall.position = CENTER + Vector2(34, 0)
	scene.add_child(wall)
	await _step(18)
	check(player.health == hp, "sword cannot hit through cover")
	soldier.queue_free()
	var blocked := _make_enemy("ranged_soldier", Vector2(145, 0))
	await _step(4)
	blocked.perform_attack(player.global_position, player)
	await _step(25)
	check(blocked.warning.points[-1].length() < 110, "line ends at the wall")
	await _step(32)
	check(player.health == hp and not _projectile(&"arrow"), "arrow is stopped by cover")
	blocked.queue_free()
	wall.queue_free()

func _playtest_scene() -> void:
	scene.queue_free()
	await _step(3)
	scene = load("res://Scenes/CombatTestScene.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await _step(15)
	var slots: Array = scene.get_node("Player/SkillManager").active_skills
	check(slots[0].skill_id == "fireball" and slots[1].skill_id == "ice_spike", "playtest starts with both skills")
	var camp: EncounterPoint = scene.get_node("WorldManager/WorldMap/Encounters/crossroads")
	check(camp.enemies.size() == 5, "playtest activates real crossroads encounter")
	await _step(42, "crossroads")
	check(camp.enemies.values().any(func(e): return e is RangedEnemy and e.attack_time >= 0), "archer AI begins draw within shooting range")
