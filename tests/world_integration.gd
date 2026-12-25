extends SceneTree

var failures := 0
var checks := 0
var world: Node
var player: Node2D
var game: Node
var skills: Node

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + message)
	else:
		print("PASS: " + message)

func frames(count: int = 4) -> void:
	for index in range(count):
		await physics_frame
		await process_frame

func _run() -> void:
	var scene: Node = load("res://Scenes/WorldTestScene.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await frames(8)
	game = scene.get_node("GameManager")
	skills = scene.get_node("Player/SkillManager")
	world = scene.get_node("WorldManager")
	player = scene.get_node("Player")
	world.set_physics_process(false)
	player.set_physics_process(false)
	player.input_enabled = false
	player.max_health = 100000
	player.health = 100000
	check(world.initialized, "world initializes")
	check(world.encounters.size() == 6, "six authored encounters")
	check(scene.get_node("WorldManager/WorldMap/Terrain").get_child_count() >= 9, "nine terrain chunks")
	check(player.global_position == WorldLayout.SPAWN, "safe spawn")
	var directions := [Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2.RIGHT]
	for row in range(directions.size()):
		var walking := true
		for pose in [1, 2, 3, 0]:
			player.update_walk_animation(.125, directions[row])
			walking = walking and player.player_sprite.frame_coords == Vector2i(pose, row)
		player.update_walk_animation(0, Vector2.ZERO)
		check(walking and not player.player_sprite.flip_h, "traveler walk and idle row %d" % row)
	for id in SkillRegistry.get_skill_ids():
		check(UIStyleFactory.skill_icon(id) != null, "skill has an icon: " + id)
	for point in world.encounters:
		check(not world.find_navigation_path(WorldLayout.SPAWN, point.global_position).is_empty(), "reachable: " + str(point.encounter_id))
		check(point.config.validate().is_empty(), "valid config: " + str(point.encounter_id))
	for road in WorldLayout.roads():
		for position in road:
			check(world.is_walkable(position), "road waypoint is walkable: " + str(position))
		var clear_road := true
		for index in range(road.size() - 1):
			for sample in range(41):
				var position: Vector2 = road[index].lerp(road[index + 1], sample / 40.0)
				for obstacle in WorldLayout.obstacles():
					if obstacle.grow(32).has_point(position):
						clear_road = false
		check(clear_road, "entire road centerline is unobstructed")
	var camp: EncounterPoint = world.encounters[0]
	camp.update_encounter(player, 0.1)
	check(camp.enemies.is_empty(), "distant camp remains dormant")
	player.global_position = camp.global_position + Vector2(400, 0)
	camp.update_encounter(player, 0.1)
	await frames()
	check(camp.enemies.size() == 3, "activation creates configured members")
	camp.update_encounter(player, 0.1)
	check(camp.enemies.size() == 3, "activation is idempotent")
	await _test_cross_chunk_combat(camp)
	var victim: EnemyCharacter = camp.enemies.values()[0]
	_test_foot_ring(victim)
	victim.take_damage(100000, player)
	check(not victim.foot_ring.visible, "death hides the ring before the sprite fades")
	await frames()
	check(not victim.is_targetable(), "dead enemies cannot be targeted during their animation")
	check(camp.enemies.size() == 2 and camp.record.dead_members.size() == 1, "death tracked by stable member ID")
	var survivor: EnemyCharacter = camp.enemies.values()[0]
	survivor.take_damage(20, player)
	await frames(10)
	survivor.global_position += Vector2(80, 0)
	var before := survivor.global_position
	survivor.buff_system.apply_buff(BuffSystem.BuffType.SLOW, 4, 0.3, player)
	player.global_position = WorldLayout.SPAWN
	camp.update_encounter(player, 0.1)
	check(camp.state == EncounterPoint.State.LEASHING, "retreat starts return")
	check(survivor.foot_ring.muted and survivor.foot_ring.marks.is_empty(), "return mutes the ring and clears marks")
	check(not survivor.is_targetable(), "returning enemies are excluded from skill targeting")
	var health_before := survivor.health
	survivor.take_damage(20, player)
	check(survivor.health == health_before, "returning members cannot be farmed at leash edge")
	await frames(100)
	check(survivor.global_position.distance_to(survivor.home_position) < before.distance_to(survivor.home_position), "return movement heads home")
	for enemy in camp.enemies.values():
		enemy.global_position = enemy.home_position
	camp.update_encounter(player, 3)
	check(camp.state == EncounterPoint.State.DORMANT, "returned camp sleeps after reset delay")
	check(survivor.health == survivor.max_health, "partial reset heals survivors")
	check(not survivor.is_targetable(), "sleeping enemies cannot be targeted")
	check(survivor.foot_ring.muted, "sleeping survivors keep the muted ring")
	player.global_position = camp.global_position + Vector2(400, 0)
	camp.update_encounter(player, 0.1)
	check(camp.enemies.size() == 2, "partial reset keeps dead members dead")
	check(survivor.is_targetable(), "reactivated enemies can be targeted")
	check(not survivor.foot_ring.muted and survivor.foot_ring.marks.is_empty(), "reactivated ring returns to normal")
	for enemy in camp.enemies.values().duplicate():
		enemy.take_damage(100000, player)
	await frames()
	check(camp.state == EncounterPoint.State.CLEARED, "camp clears after all deaths")
	check(player.level == 2 and player.experience == 0, "first camp grants one level from 90 kill XP plus 60 clear XP")
	camp.activate()
	camp._check_completion()
	check(camp.enemies.is_empty() and player.experience == 0, "cleared camp never pays twice")
	await _test_level_choices()
	await _test_custom_point()
	await _test_navigation_and_blink()
	await _test_full_reset_rewards()
	await _test_splitter()
	await _test_all_configs()
	await _test_death_and_restart(scene)
	await _test_boss()
	await _test_exhausted_library()
	await _test_menu()
	print("WORLD_TEST_RESULT checks=%d failures=%d" % [checks, failures])
	current_scene.queue_free()
	await frames(3)
	quit(1 if failures else 0)

func _test_foot_ring(enemy: EnemyCharacter) -> void:
	const Buff := BuffSystem.BuffType
	var ring := enemy.foot_ring
	var buffs := enemy.buff_system as BuffSystem
	check(Buff.values().all(func(type): return EnemyFootRing.COLORS.has(type)), "all buff types have a foot ring style")
	check(ring.visible and ring.position.y > 0 and ring.z_index < 0, "ring sits at the feet below sprites")
	check(not ring.muted and ring.marks.is_empty(), "active enemy starts with a plain ring")
	var radius := ring.radius
	var anchor := ring.position
	var rest_scale: Vector2 = enemy.sprite.scale
	enemy.sprite.scale *= 1.1
	buffs.apply_buff(Buff.POISON, 5, 0.2, player)
	buffs.apply_buff(Buff.POISON, 5, 0.2, player)
	check(ring.marks == [Buff.POISON], "stacking a buff keeps one mark")
	check(ring.radius == radius and ring.position == anchor, "attack scale does not move the ring")
	enemy.sprite.scale = rest_scale
	buffs.apply_buff(Buff.SILENCE, 4, 1, player)
	buffs.apply_buff(Buff.SLOW, 3, 0.2, player)
	buffs.apply_buff(Buff.STUN, 0.5, 1, player)
	check(ring.marks == [Buff.STUN, Buff.SLOW, Buff.POISON], "three visible marks follow stable control priority")
	paused = true
	buffs.clear_buffs_by_type(Buff.POISON)
	check(not ring.muted and ring.marks == [Buff.STUN, Buff.SLOW, Buff.SILENCE], "paused ring exposes the next active mark on removal")
	paused = false
	buffs._update_all_buffs()
	check(ring.marks == [Buff.SLOW, Buff.SILENCE], "expired stun disappears from the ring")
	buffs.clear_all_buffs()
	check(ring.marks.is_empty(), "clearing statuses restores the plain ring")

func _test_cross_chunk_combat(point: EncounterPoint) -> void:
	var target: EnemyCharacter = point.enemies.values()[1]
	target.set_physics_process(false)
	player.global_position = Vector2(1270, target.global_position.y)
	var health_before := target.health
	player.create_basic_attack_projectile(target.global_position)
	await frames(65)
	check(target.health < health_before, "projectile crosses chunk boundary and damages enemy")
	target.set_physics_process(true)
	player.global_position = Vector2(1250, 2700)
	for i in range(30):
		await physics_frame
		player.velocity = Vector2(200, 0)
		player.move_and_slide()
	check(player.global_position.x > 1280, "physical player movement crosses chunk boundary")
	player.global_position = point.global_position + Vector2(400, 0)

func _choose_first() -> void:
	check(paused and game.choices.is_visible_in_tree(), "skill choice pauses combat")
	if game.choices.get_child_count() == 0:
		check(false, "skill choices available")
		return
	var previous: int = skills.owned_skills.size()
	var button: Button = game.choices.get_child(0)
	var label := button.text
	button.pressed.emit()
	check(skills.owned_skills.size() == previous + 1, "choice learns one new skill")
	var learned: SkillBase = skills.owned_skills.values().back()
	check(label.begins_with(learned.skill_name), "the displayed choice matches the learned skill")

func _test_level_choices() -> void:
	check(game.choices.get_child_count() == 3, "first level offers three skills")
	_choose_first()
	check(not paused and skills.active_skills[0] != null, "first skill is equipped and play resumes")
	var hp: int = player.max_health
	var mp: int = player.max_mana
	player.gain_experience(4 * player.EXPERIENCE_PER_LEVEL + 17)
	await frames()
	check(player.level == 6 and player.experience == 17, "burst XP carries overflow across four levels")
	check(player.max_health == hp + 80 and player.max_mana == mp + 60, "each level grants stat growth")
	for i in range(4):
		check(game.pending_choices == 4 - i, "one choice per pending level")
		_choose_first()
	check(not paused and skills.owned_skills.size() == 5, "all choices resolved")
	check(null not in skills.active_skills and skills.owned_skills.values().back() not in skills.active_skills, "fifth skill stays in library")
	var ui: Node = current_scene.get_node("UI/UIManager")
	ui._toggle_skill_swap()
	check(ui.library.get_child_count() == 5, "learned skills are available for swapping")
	ui.slots.get_child(2).get_child(1).pressed.emit()
	ui.library.get_child(4).pressed.emit()
	check(skills.active_skills[2] == skills.owned_skills.values().back(), "library equips into the free slot")
	ui._toggle_skill_swap()
	game.pause_game()
	check(paused and game.actions.is_visible_in_tree(), "manual pause shows actions")
	game.actions.get_node("Continue").pressed.emit()
	check(not paused and not game.panel.visible, "manual pause resumes")

func _test_navigation_and_blink() -> void:
	var point := EncounterPoint.new()
	point.encounter_id = &"navigation_test"
	point.config = EncounterConfig.new()
	var group := EncounterSpawnGroup.new()
	group.count = 1
	group.spawn_radius = 0
	point.config.spawn_groups.append(group)
	world.get_node("WorldMap/Encounters").add_child(point)
	point.global_position = Vector2(1000, 2450)
	point.setup(world, world.world_state.encounter(point.encounter_id))
	point.activate()
	var enemy: EnemyCharacter = point.enemies.values()[0]
	enemy.global_position = Vector2(1120, 2080)
	check(not world.is_walkable(enemy.global_position), "wall-adjacent fixture lies in inflated navigation cell")
	check(not world.find_navigation_path(enemy.global_position, enemy.home_position).is_empty(), "wall-adjacent start resolves to reachable navigation cell")
	point.begin_return()
	enemy.buff_system.apply_buff(BuffSystem.BuffType.STUN, 8, 1, player)
	enemy.current_speed = 500
	player.global_position = WorldLayout.SPAWN
	await frames(160)
	check(enemy.global_position.distance_to(enemy.home_position) < 16, "enemy returns around rock shelf with physical collisions")
	check(not enemy.is_stunned, "returning enemy clears newly applied crowd control")
	enemy.set_physics_process(false)
	enemy.encounter_returning = false
	enemy.global_position = Vector2(1120, 2080)
	player.global_position = Vector2(1120, 2380)
	var health_before := enemy.health
	player.create_basic_attack_projectile(enemy.global_position)
	await frames(50)
	check(enemy.health == health_before, "world rock shelf blocks projectile damage")
	point.queue_free()
	await frames()
	var blink := BlinkSkill.new(player, player.get_node("SkillManager"))
	player.global_position = Vector2(150, 2600)
	blink.execute_skill_effect(Vector2(-100, 2600), null)
	check(player.global_position.x >= 125, "blink cannot leave world boundary")
	player.global_position = Vector2(1000, 2400)
	blink.execute_skill_effect(Vector2(1000, 2200), null)
	check(player.global_position.y >= 2333, "blink trims destination before solid terrain")
	player.global_position = Vector2(1200, 2600)
	blink.execute_skill_effect(Vector2(1400, 2600), null)
	check(player.global_position == Vector2(1400, 2600), "blink crosses chunk boundary on clear ground")
	player.global_position = WorldLayout.SPAWN

func _test_full_reset_rewards() -> void:
	var point: EncounterPoint = world.encounters[4]
	player.global_position = point.global_position + Vector2(400, 0)
	point.activate()
	await frames()
	point.enemies["elite/0"].take_damage(100000, player)
	await frames()
	check(point.record.rewarded_members.has("elite/0"), "real elite death enters reward ledger")
	player.global_position = WorldLayout.SPAWN
	point.begin_return()
	for member in point.enemies.values():
		member.global_position = member.home_position
	point.update_encounter(player, 3)
	await frames()
	point.activate()
	await frames()
	check(point.enemies.has("elite/0"), "full reset revives previously killed member")
	var xp_before: int = player.experience
	point.enemies["elite/0"].take_damage(100000, player)
	await frames()
	check(player.experience == xp_before, "revived member cannot grant XP twice")

func _test_all_configs() -> void:
	for point in world.encounters:
		if point.state == EncounterPoint.State.CLEARED:
			continue
		player.global_position = point.global_position + Vector2(400, 0)
		point.update_encounter(player, 0.1)
		await frames()
		check(not point.enemies.is_empty() and not point.spawn_failed, "all configured members spawn: " + str(point.encounter_id))
		for enemy in point.enemies.values():
			check(world.is_walkable(enemy.home_position), "enemy home on navigable ground")
		player.global_position = WorldLayout.SPAWN
		point.begin_return()
		for enemy in point.enemies.values():
			enemy.global_position = enemy.home_position
		point.update_encounter(player, 3)

func _test_custom_point() -> void:
	var point := load("res://Scenes/world/EncounterPoint.tscn").instantiate() as EncounterPoint
	point.encounter_id = &"config_only_extension"
	point.config = EncounterConfig.new()
	point.config.reset_policy = EncounterConfig.ResetPolicy.NO_RESET
	var group := EncounterSpawnGroup.new()
	group.group_id = &"test_archers"
	group.enemy_type = "ranged_soldier"
	group.count = 2
	var custom_scene := PackedScene.new()
	var custom_enemy := MeleeEnemy.new()
	check(custom_scene.pack(custom_enemy) == OK, "custom EnemyCharacter scene can be packed")
	custom_enemy.free()
	group.enemy_scene = custom_scene
	point.config.spawn_groups.append(group)
	world.get_node("WorldMap/Encounters").add_child(point)
	point.global_position = Vector2(2800, 2670)
	check(point.setup(world, world.world_state.encounter(point.encounter_id)), "new resource-only encounter accepted")
	player.global_position = point.global_position + Vector2(400, 0)
	point.update_encounter(player, 0.1)
	await frames()
	check(point.enemies.size() == 2, "new config creates requested type and count")
	check(point.enemies.values()[0] is MeleeEnemy, "custom enemy_scene overrides factory enemy type")
	var enemy: EnemyCharacter = point.enemies.values()[0]
	check(enemy.foot_ring != null, "custom enemy scenes inherit a foot ring")
	enemy.take_damage(17, player)
	var health := enemy.health
	player.global_position = WorldLayout.SPAWN
	point.begin_return()
	for member in point.enemies.values():
		member.global_position = member.home_position
	point.update_encounter(player, 3)
	check(enemy.health == health, "no_reset preserves surviving health")
	var bad := EncounterConfig.new()
	check(not bad.validate().is_empty(), "empty config rejected")
	bad.spawn_groups = [group, group]
	check(not bad.validate().is_empty(), "duplicate group IDs rejected")
	point.queue_free()
	await frames()

func _test_boss() -> void:
	var point: EncounterPoint = world.encounters[5]
	player.global_position = point.global_position + Vector2(-400, 0)
	point.update_encounter(player, 0.1)
	await frames()
	var boss: EnemyCharacter = point.enemies.get("boss/0")
	check(boss != null, "final encounter spawns its boss")
	if boss == null:
		return
	boss.set_process(false)
	boss.summon_minions()
	await frames()
	check(point.enemies.size() >= 5, "boss summons belong to same encounter")
	check(point.enemies.values().all(func(enemy): return enemy.foot_ring != null), "boss and summoned enemies have rings")
	check(boss.foot_ring.radius > 32, "boss ring fits the larger sprite")
	player.global_position = WorldLayout.SPAWN
	point.begin_return()
	for member in point.enemies.values():
		member.global_position = member.home_position
	point.update_encounter(player, 3)
	await frames()
	check(point.enemies.is_empty() and not point.initialized, "full reset removes live members and summons")
	player.global_position = point.global_position + Vector2(-400, 0)
	point.update_encounter(player, 0.1)
	await frames()
	check(point.enemies.has("boss/0"), "full reset can rebuild roster")
	boss = point.enemies["boss/0"]
	boss.set_process(false)
	boss.summon_minions()
	await frames()
	boss.take_damage(100000, player)
	await frames()
	check(not game.victory and point.state == EncounterPoint.State.ACTIVE, "boss death waits for surviving summons")
	check(player.level == 2 and player.experience == 50, "boss kill grants XP while adds remain")
	_choose_first()
	for pass_index in range(3):
		for enemy in point.enemies.values().duplicate():
			enemy.take_damage(100000, player)
		await frames()
	check(point.state == EncounterPoint.State.CLEARED, "final encounter includes splits")
	check(player.level == 4 and player.experience == 50, "only boss and completion grant XP")
	check(paused and game.victory and game.actions.is_visible_in_tree(), "final clear immediately wins")
	check(not game.choices.visible and game.pending_choices == 0, "victory takes priority over final level choices")
	check(not game.actions.get_node("Continue").visible, "winning ends this run")

func _test_splitter() -> void:
	var point: EncounterPoint = world.encounters[2]
	player.global_position = point.global_position + Vector2(400, 0)
	point.update_encounter(player, 0.1)
	await frames()
	var before: int = point.enemies.size()
	var splitter: EnemyCharacter = point.enemies.get("splitters/0")
	check(splitter != null, "splitter config loads")
	if splitter == null:
		return
	splitter.take_damage(100000, player)
	check(point.pending_spawns > 0, "split reserves members before parent death")
	await frames()
	check(point.enemies.size() == before + 2, "three child splits replace parent")
	check(point.state != EncounterPoint.State.CLEARED, "pending splits prevent premature clear")
	check(point.enemies.has("splitters/0/split/0"), "split child has stable ID")
	var child: EnemyCharacter = point.enemies["splitters/0/split/0"]
	check(child.foot_ring.radius < splitter.foot_ring.radius, "split child inherits a smaller ring")

func _test_death_and_restart(scene: Node) -> void:
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.die()
	check(paused and game.actions.is_visible_in_tree(), "death pauses and opens panel")
	scene.get_node("GameManager").continue_game()
	check(not paused and not player.is_dead and player.global_position == WorldLayout.SPAWN, "continue respawns at safe camp")
	scene.get_node("GameManager").restart_game()
	await frames(8)
	game = current_scene.get_node("GameManager")
	world = current_scene.get_node("WorldManager")
	player = current_scene.get_node("Player")
	skills = player.get_node("SkillManager")
	world.set_physics_process(false)
	player.set_physics_process(false)
	check(world.encounters[0].record.dead_members.is_empty(), "restart creates fresh run state")
	check(player.level == 1 and player.experience == 0 and skills.owned_skills.is_empty(), "restart clears growth")

func _test_exhausted_library() -> void:
	game.actions.get_node("Restart").pressed.emit()
	await frames(8)
	game = current_scene.get_node("GameManager")
	player = current_scene.get_node("Player")
	skills = player.get_node("SkillManager")
	var ids := SkillRegistry.get_skill_ids()
	for id in ids.slice(0, ids.size() - 1):
		skills.learn_skill(SkillRegistry.create_skill(id, player, skills))
	player.gain_experience(player.EXPERIENCE_PER_LEVEL * 2)
	await frames()
	check(game.choices.get_child_count() == 1, "only the last unlearned skill is offered")
	_choose_first()
	check(not paused and game.pending_choices == 0, "exhausted pool discards excess choices")
	var hp: int = player.max_health
	player.gain_experience(player.EXPERIENCE_PER_LEVEL)
	await frames()
	check(not paused and player.max_health == hp + 20, "full library grants stats without reopening choices")
	var spell: SkillBase = skills.owned_skills["blink"]
	skills.swap_skill(0, spell)
	check(spell.cast_skill(player.global_position + Vector2(100, 0)), "learned skill can be cast")
	skills.swap_skill(0, null)
	skills.swap_skill(0, spell)
	check(not skills.get_skill_instance(0).can_cast(), "re-equipping cannot bypass cooldown")
	var effect: Node = spell.create_skill_effect("instant", player.global_position)
	effect.life_time = 0.08
	effect.initialize()
	game.pause_game()
	var remaining := spell.get_cooldown_remaining()
	await frames(12)
	check(is_instance_valid(effect), "skill effects stay alive while paused")
	check(is_equal_approx(spell.get_cooldown_remaining(), remaining), "pause freezes cooldowns")
	game.continue_game()
	await frames(12)
	check(not is_instance_valid(effect), "skill effects expire after resuming")
	check(spell.get_cooldown_remaining() < remaining, "play resumes cooldowns")

func _test_menu() -> void:
	game.pause_game()
	game.actions.get_node("Menu").pressed.emit()
	await frames()
	check(not paused and current_scene.name == "MainMenu", "return to menu unpauses")
	current_scene.get_node("VBoxContainer/StartButton").pressed.emit()
	await frames(8)
	check(current_scene.get_node("WorldManager").initialized, "menu starts the open world")
