extends "res://tests/CombatArena.gd"

const Buff := BuffSystem.BuffType
var skills: Dictionary[String, SkillBase]
var target: EnemyCharacter
var camera_rig: Camera2D

func _run() -> void:
	capture_dir = "res://.godot/world-qa/showcase/"
	capture_stride = 3
	await setup_arena(1.35)
	player.position = CENTER - Vector2(154, 0)
	camera_rig = player.get_node("Camera2D")
	await _spells()
	await _boosts()
	await _specialists()
	await _boss()
	print("SHOWCASE_FRAMES ", frame)
	recording = false
	await _interruptions()
	await _travel()
	print("SHOWCASE_RESULT checks=%d failures=%d" % [checks, failures])
	scene.queue_free()
	await _step(4)
	quit(1 if failures else 0)

func _spawn(id: String, offset: Vector2, active := false) -> EnemyCharacter:
	var unit := EnemyFactory.create_enemy(id)
	unit.position = CENTER + offset
	unit.collision_layer = 4
	unit.collision_mask = 3
	scene.add_child(unit)
	unit.set_physics_process(active)
	return unit

func _cast(id: String, at: Vector2) -> void:
	player.mana = player.max_mana
	var skill: SkillBase = SkillRegistry.create_skill(id, player, player.get_node("SkillManager"))
	skills[id] = skill
	check(skill.cast_skill(at), "cast " + id)

func _count(kind: StringName) -> int:
	return effects.get_children().filter(func(e): return (e is FieldArt or e is SpellLink) and e.kind == kind).size()

func _spells() -> void:
	target = _spawn("melee_soldier", Vector2(65, 0))
	var archer := _spawn("ranged_soldier", Vector2(149, -82))
	var guard := _spawn("melee_soldier", Vector2(154, 79))
	for unit in [target, archer, guard]:
		unit.max_health = 1600
		unit.health = 1600
		unit.update_health_bar()
	var point := target.position
	await _step(8)
	for id in ["split_shot", "poison_shot", "tornado", "sonic_wave", "shockwave"]:
		var before := target.health
		_cast(id, point)
		if id == "split_shot":
			check(scene.get_node("CombatFeedback").get_child_count() == 1, "volley shares a launch sound")
		await _step(14 if id == "split_shot" else 21, id)
		var shot := _projectile(id)
		check(shot != null and shot.get_child(-1) is ProjectileArt and not shot.sprite.visible, "flight " + id)
		await _step(39 if id in ["tornado", "sonic_wave"] else 21)
		check(target.health < before, "contact " + id)
		match id:
			"split_shot":
				check(archer.health < 1600 and guard.health < 1600, "split hits distinct targets")
			"poison_shot":
				check(Buff.POISON in target.foot_ring.marks, "poison shows on ring")
			"tornado":
				check(target.is_stunned and shot.hit_targets.count(target) == 1, "one tornado hit and stun")
			"sonic_wave":
				check(Buff.SLOW in target.foot_ring.marks and target.position.x > point.x, "slow and knockback")
		await _step(12)
		target.buff_system.clear_all_buffs()
		target.position = point
	player.health = 64
	for id in ["chain_lightning", "snipe", "drain_life"]:
		var before := target.health
		_cast(id, point)
		check(target.health < before and _count(id) == (3 if id == "chain_lightning" else 1), "links " + id)
		await _step(5 if id != "drain_life" else 18, id)
		await _step(29)
	check(player.health > 64, "drain heals caster")
	var hp := target.health
	_cast("meteor", point)
	await _step(18, "meteor")
	check(target.health == hp and _count("meteor") == 1, "fall precedes impact")
	var saved := guard.health
	guard.create_tween().tween_property(guard, "position:x", guard.position.x + 55, 0.11)
	await _step(12, "impact")
	check(hp - target.health == 62 and guard.health == saved, "meteor samples positions at landing")
	check(camera_rig.offset.length() > 0 and camera_rig.offset.length() <= 2.6, "small camera kick")
	guard.create_tween().tween_property(guard, "position:x", guard.position.x - 55, 0.4)
	await _step(27)
	check(camera_rig.offset == Vector2.ZERO, "camera restored")
	_cast("void_prison", point)
	await _step(23, "chains")
	check(not target.is_stunned, "prison warning")
	await _step(14, "prison")
	check(target.is_stunned and _count("prison_snap") == 1, "prison locks")
	await _step(22)
	hp = target.health
	_cast("flame_storm", point)
	await _step(21, "storm")
	check(target.health == hp, "fire waits one interval")
	await _step(45)
	check(hp - target.health == 20, "two storm ticks")
	_cast("blink", CENTER + Vector2(-42, -50))
	await _step(9, "blink")
	check(_count("blink") == 2 and player.position.distance_to(CENTER + Vector2(-42, -50)) < 1, "blink marks both ends")
	await _step(19)
	for unit in [target, archer, guard]:
		unit.queue_free()

func _boosts() -> void:
	for id in ["heal", "mana_restore", "swift_strike", "frost_armor"]:
		_cast(id, player.position)
		await _step(13, id)
		check(player.has_node("Aura_" + id), "buff art " + id)
		if id == "frost_armor":
			player.take_damage(5)
			check(player.get_node("Aura_frost_armor").flash > 0, "armor flares on damage")
		await _step(26)
		player.buff_system.clear_all_buffs()
		await _step(2)
		check(not player.has_node("Aura_" + id), "remove aura " + id)
	check(skills.size() == SkillRegistry.get_skill_ids().size() - 2, "all remaining skills exercised")
	check(not is_instance_valid(skills["flame_storm"].storm_timer) and _count("flame_storm") == 0, "storm cleanup")

func _specialists() -> void:
	player.position = CENTER + Vector2(-98, 0)
	player.health = player.max_health
	var blob := _spawn("splitter", Vector2(38, 0))
	var healer := _spawn("healer", Vector2(153, -54))
	blob.health = 40
	await _step(3)
	healer._try_heal_allies()
	await _step(15, "mend")
	check(blob.health == 70 and _count("mend") == 1, "one ally healed")
	blob.perform_attack(player.position, player)
	await _step(12, "slime")
	check(_projectile(&"slime") != null, "slime projectile")
	await _step(20)
	blob.die()
	await _step(9, "split")
	check(_count("split") == 1, "split splash")
	var mini := _spawn("mini_splitter", Vector2(17, 27))
	mini.perform_attack(player.position, player)
	await _step(9, "mini")
	check(_projectile(&"slime_mini") != null, "mini projectile")
	await _step(23)
	for unit in [healer, mini, blob]:
		unit.queue_free()
	var elite := _spawn("elite_melee", Vector2(27, 0), true) as EliteEnemy
	await _step(3)
	var hp := player.health
	elite.perform_attack(player.position, player)
	await _step(36, "heavy")
	check(hp == player.health and elite.warning.locked and elite.warning.points == elite.strike_sector(), "heavy slash windup")
	await _step(11, "cleave")
	check(hp - player.health == 20 and not _projectile(&"slash"), "heavy melee contact")
	await _step(25)
	elite.queue_free()
	var bomber := _spawn("bomber", Vector2(-25, 0), true) as BomberEnemy
	bomber.current_target = player
	hp = player.health
	await _step(27, "fuse")
	check(bomber.fuse != null and player.health == hp, "fuse before contact")
	await _walk(Vector2.LEFT, 20)
	check(not is_instance_valid(bomber) and hp == player.health, "walk out of explosion")
	await _step(23)

func _walk(direction: Vector2, ticks: int) -> void:
	for i in range(ticks):
		player.position += direction * player.current_speed / 60
		player.update_walk_animation(1.0 / 60, direction)
		await _step(1)
	player.update_walk_animation(0, Vector2.ZERO)

func _boss() -> void:
	player.position = CENTER + Vector2(-80, 0)
	player.update_facing_direction(Vector2.RIGHT)
	player.update_walk_animation(0, Vector2.ZERO)
	var boss := _spawn("boss", Vector2(90, 0), true) as BossEnemy
	boss.current_target = player
	var hp := player.health
	await _step(13, "orb")
	check(_projectile(&"boss_orb") != null and _count("summon") == 1, "first phase summons and fires")
	await _step(37)
	check(hp - player.health == 25, "orb hits once")
	boss.health = 250
	boss.update_health_bar()
	boss.attack_ready = true
	var at := player.position
	hp = player.health
	await _step(18, "boss")
	check(boss.second_phase and boss.warning and boss.warning.global_position == at, "half health locks location")
	await _walk(Vector2.LEFT, 27)
	check(boss.warning.global_position == at, "warning stays at locked location")
	await _walk(Vector2.LEFT, 11)
	await _step(6, "blast")
	check(hp == player.health and _count("boss_blast") == 1, "walk out of boss blast")
	await _step(29)
	boss.queue_free()
	await _step(3)

func _interruptions() -> void:
	player.health = player.max_health
	player.position = CENTER
	var bomber := _spawn("bomber", Vector2(70, 0), true) as BomberEnemy
	bomber.current_target = player
	await _step(8)
	bomber.position.x -= 15
	await _step(2)
	check(bomber.fuse.global_position == bomber.global_position, "fuse follows displaced bomber")
	var saved := bomber.fuse_time
	paused = true
	await _step(48)
	check(bomber.fuse_time == saved and bomber.fuse.age == saved, "pause freezes fuse")
	paused = false
	bomber.set_stunned(true)
	await _step(45)
	check(_count("fuse") == 0 and player.health == player.max_health, "stun interrupts fuse")
	bomber.set_stunned(false)
	await _step(48)
	check(player.max_health - player.health == 30, "explosion hits only once")
	var boss := _spawn("boss", Vector2(159, 0), true) as BossEnemy
	boss.set_process(false)
	boss.current_target = player
	boss.health = 200
	var hp := player.health
	await _step(58)
	check(hp - player.health == 25, "boss blast hits once")
	boss.attack_ready = true
	await _step(4)
	check(_projectile(&"boss_orb") != null, "second phase alternates")
	await _step(35)
	boss.attack_ready = true
	await _step(5)
	check(boss.warning != null, "next blast begins")
	boss.begin_encounter_return()
	hp = player.health
	await _step(57)
	check(_count("boss_warning") == 0 and player.health == hp, "return cancels blast")
	boss.queue_free()
	var elite := _spawn("elite_melee", Vector2(36, 0), true) as EliteEnemy
	elite.poison_attack_chance = 1
	elite.perform_attack(player.position, player)
	await _step(42)
	check(not player.buff_system.has_buff(Buff.POISON), "poison waits for contact")
	await _step(5)
	check(player.buff_system.has_buff(Buff.POISON), "poison applies on contact")
	player.buff_system.clear_all_buffs()
	elite.queue_free()
	await _step(45)
	check(effects.get_child_count() == 0, "no stale effects")
	await _stop_threats()

func _stop_threats() -> void:
	player.health = player.max_health
	var boss := _spawn("boss", Vector2(159, 0), true) as BossEnemy
	boss.set_process(false)
	boss.current_target = player
	boss.health = 200
	await _step(14)
	boss.set_stunned(true)
	await _step(59)
	check(player.health == player.max_health and not boss.warning and _count("boss_blast") == 0, "stun interrupts blast")
	boss.set_stunned(false)
	boss.attack_ready = true
	boss.next_blast = true
	await _step(14)
	check(boss.warning != null, "boss can start a new blast")
	boss.die()
	await _step(54)
	check(player.health == player.max_health and _count("boss_warning") == 0, "death cancels blast")
	var bomber := _spawn("bomber", Vector2(66, 0), true) as BomberEnemy
	bomber.current_target = player
	await _step(12)
	bomber.take_damage(999, player)
	await _step(48)
	check(player.max_health - player.health == 30 and _count("fuse") == 0, "lethal damage detonates once")

func _travel() -> void:
	scene.queue_free()
	await _step(3)
	scene = load("res://Scenes/CombatTestScene.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await _step(14)
	check(scene.get_node("Player/SkillManager").owned_skills.size() == 18, "practice has full library")
	for i in [1, 2, 3, 0]:
		var event := InputEventKey.new()
		event.keycode = KEY_F1 + i
		event.pressed = true
		root.push_input(event)
		await _step(10)
		var camp := scene.get_node("WorldManager/WorldMap/Encounters/" + scene.CAMPS[i]) as EncounterPoint
		check(camp.state == EncounterPoint.State.ACTIVE and scene.get_node("Player").position.distance_to(camp.position) < 400, "travel to " + camp.name)
