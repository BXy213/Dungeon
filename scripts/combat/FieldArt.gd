class_name FieldArt
extends Node2D

# Only draws the event. The owner resolves damage or cancellation.
var kind: StringName
var radius: float
var duration: float
var age := 0.0
var interval := 0.5

static func play(source: Node2D, at: Vector2, style: StringName, size: float, seconds: float) -> FieldArt:
	var fx := FieldArt.new()
	fx.kind = style
	fx.radius = size
	fx.duration = seconds
	fx.z_index = -3
	source.get_tree().current_scene.get_node("SkillEffects").add_child(fx)
	fx.global_position = at
	if style in [&"fuse", &"boss_warning"]:
		fx.set_process(false)
		source.tree_exiting.connect(fx.queue_free, CONNECT_ONE_SHOT)
	CombatFeedback.emit_at(source.get_tree().current_scene, at, style)
	return fx

# Enemy warnings sample physics time so a pause or interruption cannot
# leave an independent visual countdown running.
func sample_warning(elapsed: float) -> void:
	age = elapsed
	queue_redraw()

func _process(delta: float) -> void:
	age += delta
	if age >= duration:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	var t := clampf(age / duration, 0, 1)
	var tint: Color = CombatFX.COLORS[kind]
	var fade := 1 - t
	match kind:
		&"meteor", &"void_prison", &"boss_warning", &"fuse":
			var enemy := kind in [&"boss_warning", &"fuse"]
			var edge := Color("ff5347") if enemy else tint
			_rim(edge, 0.18 + 0.15 * t)
			draw_arc(Vector2.ZERO, radius - 5, -PI / 2, -PI / 2 + TAU * t, 72, Color("fff9cc"), 3, true)
			for i in range(8):
				var a := i * PI / 4 + t * 0.55
				var v := Vector2.from_angle(a)
				var anchor := v * radius * (0.32 + 0.66 * fade)
				draw_colored_polygon(PackedVector2Array([anchor - v * 10, anchor + v.orthogonal() * 5,
						anchor + v * 4, anchor - v.orthogonal() * 5]), edge)
			if kind == &"meteor":
				_meteor(t)
			elif kind == &"void_prison":
				_chains(t)
			elif enemy:
				draw_circle(Vector2.ZERO, radius * t, Color("c71835", 0.17))
				draw_arc(Vector2.ZERO, maxf(1, radius * t), 0, TAU, 64, edge, 2, true)
				for i in range(4):
					CombatFX.glint(self, Vector2.from_angle(i * PI / 2 + t) * (radius - 9), 6, Color.WHITE)
		&"flame_storm":
			var pulse := fposmod(age, interval) / interval
			_rim(tint, 0.15 + 0.13 * (1 - pulse))
			draw_arc(Vector2.ZERO, radius * (1 - pulse), 0, TAU, 64, Color("ffda74", 1 - pulse), 3, true)
			for i in range(22):
				var p := fposmod(age * 1.7 + i * 0.29, 1.0)
				var base := Vector2.from_angle(i * 2.4 + age * 0.47) * radius * sqrt((i + 1) / 24.0)
				var h := (29 + 18 * sin(i * 7.5)) * sin(p * PI)
				if h > 2:
					_flame(base, h)
		&"boss_blast":
			_blast(t)
		&"summon", &"prison_snap":
			var r := radius * (1 - fade * fade)
			draw_circle(Vector2.ZERO, r, Color(tint, 0.3 * fade))
			for i in range(3):
				draw_arc(Vector2.ZERO, maxf(1, r - 9 * i), 0, TAU, 64, Color(tint, fade), 5 - i, true)
			for i in range(8):
				var v := Vector2.from_angle(i * PI / 4 + t)
				var next := v.rotated(PI / 2)
				draw_line(v * r, next * r, Color("fff2ff", fade), 2, true)
				CombatFX.glint(self, v * r, fade * 10, Color.WHITE)
			if kind == &"prison_snap":
				_chains(1 + t)
		&"blink":
			for i in range(3):
				var a := i * TAU / 3 + t * 4
				draw_arc(Vector2.ZERO, 15 + t * 30, a, a + 1.6, 20, Color(tint, fade), 5, true)
				CombatFX.glint(self, Vector2.from_angle(a) * (20 + t * 30), 10 * fade, Color.WHITE)
		&"split":
			for i in range(14):
				var at := Vector2.from_angle(i * 2.4) * radius * (1 - fade * fade)
				at.y -= 34 * sin(t * PI)
				draw_circle(at, fade * 9, Color("542059"))
				draw_circle(at, fade * 7, tint)
				draw_circle(at - Vector2(1, 2), fade * 2.5, Color.WHITE)
		_:
			_shatter(t, tint)

func _rim(color: Color, alpha: float) -> void:
	draw_circle(Vector2.ZERO, radius, Color(color, alpha))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 96, Color("54293a"), 5, true)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 96, color, 2.8, true)

func _chains(t: float) -> void:
	for i in range(4):
		var v := Vector2.from_angle(i * PI / 2 + t * 0.45)
		var reach := clampf(t, 0, 1)
		for j in range(12):
			if j > reach * 12:
				break
			draw_set_transform(v * (radius - j * radius / 12), v.angle(), Vector2(1, 0.42 if j % 2 else 0.8))
			draw_arc(Vector2.ZERO, 7, 0, TAU, 12, Color("46235b"), 5, true)
			draw_arc(Vector2.ZERO, 7, 0, TAU, 12, Color("d7acff"), 2, true)
	draw_set_transform(Vector2.ZERO)

func _flame(base: Vector2, height: float) -> void:
	var sway := 0.15 * sin(age * 19 + base.x * 0.1)
	for i in range(3):
		var h := height * (1 - i * 0.27)
		var w := h * 0.32
		var c: Color = [Color("c63217"), Color("ff8520"), Color("fff6a4")][i]
		draw_circle(base, w, c)
		var shape := PackedVector2Array()
		for p in [Vector2(-1, 0), Vector2(-1.02, -0.53), Vector2(-0.58, -0.37),
				Vector2(0.25, -1.12), Vector2(0.33, -0.5), Vector2(0.96, -0.71), Vector2(1, 0)]:
			shape.append(base + Vector2(p.x * w + p.y * h * sway, p.y * h))
		draw_colored_polygon(shape, c)
	if height > 17:
		CombatFX.glint(self, base + Vector2(-sway * height, -height * 1.45), height * 0.10, Color("ffed86"))

func _meteor(t: float) -> void:
	var rock := Vector2(-110, -220) * (1 - t * t)
	draw_circle(Vector2.ZERO, 13 + 27 * t, Color("49202d", t * 0.45))
	draw_set_transform(rock, -0.46)
	_flame(Vector2.ZERO, 98)
	for i in range(14):
		var p := fposmod(t * 2.8 + i * 0.273, 1.0)
		var at := Vector2((28 + p * 16) * sin(i * 7.6), -p * 97)
		draw_line(at, at + Vector2.UP * (8 + i % 7), Color("ff5c11", 1 - p), 5, true)
		CombatFX.glint(self, at, 6 * (1 - p), Color("fff780"))
	draw_set_transform(rock, t * 4.5)
	var rim := PackedVector2Array([Vector2(-28, 1), Vector2(-20, -20), Vector2(2, -25),
			Vector2(19, -21), Vector2(29, -3), Vector2(24, 11), Vector2(6, 26),
			Vector2(-12, 24), Vector2(-24, 17)])
	draw_colored_polygon(rim, Color("4f2233"))
	draw_colored_polygon(PackedVector2Array([rim[0], rim[1], rim[2], Vector2(4, -9), Vector2(-13, 6)]), Color("ae4030"))
	draw_colored_polygon(PackedVector2Array([rim[3], rim[4], rim[5], Vector2(4, 0)]), Color("803035"))
	draw_colored_polygon(PackedVector2Array([rim[6], rim[7], Vector2(-9, 9), Vector2(16, 8)]), Color("88393b"))
	for vein in [PackedVector2Array([rim[1], Vector2(-3, -4), Vector2(-10, 6), rim[6]]),
			PackedVector2Array([rim[4], Vector2(9, -7), Vector2(6, -2), Vector2(-3, -4)]),
			PackedVector2Array([Vector2(-10, 6), Vector2(-14, 3), rim[8]])]:
		draw_polyline(vein, Color("e74315"), 5, true)
		draw_polyline(vein, Color("ffdb4f"), 2, true)
	rim.append(rim[0])
	draw_polyline(rim, Color("ff9922"), 2, true)

func _blast(t: float) -> void:
	var power := sin(pow(t, 0.6) * PI)
	var r: float = radius * (1 - pow(1 - t, 5))
	draw_circle(Vector2.ZERO, r, Color("45216a", 0.6 * (1 - t)))
	draw_arc(Vector2.ZERO, maxf(r, 1), 0, TAU, 64, Color("e03dda", 1 - t), 9, true)
	draw_arc(Vector2.ZERO, maxf(r, 1), 0, TAU, 64, Color("ffe9ca", 1 - t), 3, true)
	for i in range(13):
		var axis := Vector2.from_angle(i * 2.4)
		var base := axis * r * sqrt((i + 0.2) / 15.0)
		var height := (74 - 3.8 * i) * power
		if height < 1:
			continue
		var tip := base + (Vector2.UP + axis * 0.42) * height
		var width := Vector2(0.23 * height, 0)
		var foot := base + Vector2.DOWN * (0.2 * height)
		var face := PackedVector2Array([base - width, tip, base + width, foot])
		draw_colored_polygon(face, Color("582292"))
		draw_colored_polygon(PackedVector2Array([tip, base + width, foot]), Color("e945d2"))
		draw_polyline(face, Color("ffeabe", power), 2, true)
		CombatFX.glint(self, tip + Vector2.UP * (1 - power) * 25, 6 * power, Color.WHITE)

func _shatter(t: float, color: Color) -> void:
	var fade := 1 - t
	var r := radius * (1 - fade * fade * fade)
	draw_circle(Vector2.ZERO, r, Color(color, fade * 0.31))
	draw_arc(Vector2.ZERO, maxf(1, r), 0, TAU, 72, Color(color, fade), 10 * fade, true)
	draw_arc(Vector2.ZERO, maxf(1, r), 0, TAU, 72, Color("fffabe", fade), 4 * fade, true)
	for i in range(13):
		var v := Vector2.from_angle(i * 2.4)
		var tip := v * r * (0.6 + 0.32 * sin(i * 3.4))
		var crack := PackedVector2Array([v * 6, tip * 0.52 + v.orthogonal() * 6, tip])
		draw_polyline(crack, Color("602d32", fade), 5 * fade, true)
		draw_polyline(crack, Color(color, fade), 2 * fade, true)
		var stone := tip - Vector2.DOWN * sin(PI * t) * 29
		draw_rect(Rect2(stone, Vector2(7, 6) * fade), Color("774436"))
		CombatFX.glint(self, stone, 5 * fade, Color("fff4be"))
