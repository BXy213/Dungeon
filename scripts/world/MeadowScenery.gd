@tool
extends Node2D

## Cached canvas drawing only. Static bodies and navigation stay in WorldLayout.
const Layout = preload("res://scripts/world/WorldLayout.gd")
const PROPS := preload("res://art/environment/meadow_props.png")
const WALL := preload("res://art/environment/limestone.png")
enum { OAK, CYPRESS, BLOSSOM, BUSH, ARCH, COLUMN, ROCK, RUIN,
	TENT, FIRE, SIGN, CART, DAISY, LUPINE, GRASS, BANNER }
# Each source region is trimmed separately so the base sits on its anchor.
const SPRITES := [
	Rect2(4, 2, 302, 296), Rect2(393, 0, 153, 307), Rect2(629, 3, 304, 298), Rect2(954, 55, 290, 241),
	Rect2(3, 311, 306, 305), Rect2(360, 314, 228, 301), Rect2(621, 359, 308, 226), Rect2(938, 348, 311, 247),
	Rect2(2, 620, 307, 304), Rect2(346, 642, 245, 267), Rect2(627, 622, 275, 305), Rect2(937, 641, 315, 284),
	Rect2(0, 961, 307, 270), Rect2(319, 930, 285, 319), Rect2(642, 963, 287, 260), Rect2(1006, 930, 184, 321),
]
const TREES := [OAK, CYPRESS, OAK, BLOSSOM, OAK, CYPRESS]
const FLOWERS := [DAISY, GRASS, LUPINE, GRASS, DAISY]
var trails: Image
var camps: Dictionary = {}
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if not Engine.is_editor_hint():
		_camp_petals()

func _camp_petals() -> void:
	var petals := CPUParticles2D.new()
	petals.position = Layout.SPAWN + Vector2(-163, -157)
	petals.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	petals.emission_rect_extents = Vector2(70, 37)
	petals.amount = 13
	petals.lifetime = 4.5
	petals.preprocess = 4.5
	petals.direction = Vector2(1, .45)
	petals.spread = 24
	petals.initial_velocity_min = 20
	petals.initial_velocity_max = 48
	petals.gravity = Vector2(3, 9)
	petals.angular_velocity_min = -170
	petals.angular_velocity_max = 170
	petals.scale_amount_min = 2
	petals.scale_amount_max = 5
	petals.color_ramp = Gradient.new()
	petals.color_ramp.colors = PackedColorArray([Color("fff6dd00"), Color("fff4dc"), Color("ffb0b2"), Color("ff928700")])
	petals.color_ramp.offsets = PackedFloat32Array([0, .1, .72, 1])
	add_child(petals)

func _draw() -> void:
	rng.seed = 8703
	_wildflowers()
	for rect in Layout.obstacles():
		if rect.position.x == 0 or rect.position.y == 0 or rect.end.x == Layout.MAP_SIZE.x or rect.end.y == Layout.MAP_SIZE.y:
			_tree_line(rect)
		else:
			_terrace(rect)
	_camp(Layout.SPAWN)
	for p: Vector2 in camps:
		var anchor := p + Vector2(111, -79)
		_prop(BANNER, anchor, 85)
		_prop(GRASS, anchor + Vector2(-18, 4), 19)
		if camps[p]:
			_prop(ARCH, p - Vector2(0, 138), 175)
			_prop(BANNER, p + Vector2(-111, -79), 85)

func _pick(options: Array) -> int:
	return options[rng.randi_range(0, options.size() - 1)]

func _prop(id: int, base: Vector2, height: float) -> void:
	var src: Rect2 = SPRITES[id]
	var extent := (src.size * height / src.size.y).round()
	if height > 32:
		draw_set_transform(base + Vector2(height * .07, -height * .07), 0, Vector2(1, .26))
		draw_circle(Vector2.ZERO, extent.x * .52, Color("234b4350"))
		draw_circle(Vector2.ZERO, extent.x * .36, Color("23364445"))
		draw_set_transform(Vector2.ZERO)
	draw_texture_rect_region(PROPS, Rect2((base - extent * Vector2(.5, 1)).round(), extent), src)

func _wildflowers() -> void:
	for i in range(560):
		var pos := Vector2(rng.randf(), rng.randf()) * Layout.MAP_SIZE
		var cell := Vector2i(pos / Layout.MAP_SIZE * Vector2(trails.get_size()))
		if trails.get_pixelv(cell).r < .72:
			continue
		var flower := _pick(FLOWERS)
		for j in range(rng.randi_range(2, 5)):
			var offset := Vector2(rng.randf_range(-29, 29), rng.randf_range(-14, 14))
			_prop(flower if j % 2 == 0 else GRASS, pos + offset, rng.randf_range(10, 24))
	# Broken groups, slightly beyond the irregular edge of each trail.
	for road in Layout.roads():
		for i in range(road.size() - 1):
			var delta := road[i + 1] - road[i]
			for d in range(40, int(delta.length()), 82):
				var side := delta.normalized().orthogonal() * (-1 if rng.randf() < .5 else 1)
				var p := road[i] + delta.normalized() * d + side * rng.randf_range(83, 110)
				_prop(_pick(FLOWERS), p, rng.randf_range(16, 31))
				_prop(GRASS, p + Vector2(19, 5), 12)

func _tree_line(rect: Rect2) -> void:
	draw_rect(rect, Color("407956"))
	var horizontal := rect.size.x > rect.size.y
	var along := Vector2.RIGHT if horizontal else Vector2.DOWN
	var across := Vector2.DOWN if horizontal else Vector2.RIGHT
	for row in range(2):
		for d in range(0, int(rect.size.dot(along)) + 40, 69):
			var p := rect.position + along * (d + 32 * row) + across * (22 + 50 * row)
			p.y += rng.randf_range(13, 38)
			_prop(_pick(TREES), p, rng.randf_range(104, 150))
	for d in range(0, int(rect.size.dot(along)), 44):
		var inset := 98 if rect.position.dot(across) == 0 else 0
		var p := rect.position + along * d + across * (inset + rng.randf_range(-8, 8))
		_prop(_pick([BUSH, ROCK, GRASS, LUPINE]), p + Vector2(0, 20), rng.randf_range(29, 57))

func _terrace(rect: Rect2) -> void:
	var foot := Rect2(rect.position + Vector2(0, rect.size.y - 64), Vector2(rect.size.x, 64))
	draw_rect(Rect2(foot.position + Vector2(6, 11), foot.size), Color("26534356"))
	# Overlapping crowns break up the straight back edge of the shelf.
	draw_rect(rect.grow(-15), Color("376849"))
	for x in range(int(rect.position.x) + 26, int(rect.end.x), 43):
		_prop(BUSH, Vector2(x, rect.position.y + 49), 61)
	var columns := ceili(rect.size.x / 75.)
	for y in range(int(rect.position.y) + 89, int(foot.position.y) + 65, 75):
		for i in range(columns):
			var x := rect.position.x + (i + .5) * rect.size.x / columns
			_prop(_pick(TREES), Vector2(x, y + rng.randf_range(-10, 10)), rng.randf_range(110, 145))
	for y in range(int(rect.position.y) + 49, int(foot.position.y) + 36, 38):
		for x in [rect.position.x + 14, rect.end.x - 14]:
			_prop(_pick([BUSH, ROCK, BUSH]), Vector2(x, y), rng.randf_range(49, 65))
	for x in range(28, int(rect.size.x), 64):
		_prop(_pick([BUSH, RUIN, ROCK]), foot.position + Vector2(x, 10), rng.randf_range(49, 69))
	if rect.size.x > 400:
		_prop(ARCH, foot.position + Vector2(rect.size.x * .6, 5), 137)
	var count := ceili(foot.size.x / 220.)
	var width := foot.size.x / count
	for i in range(count):
		draw_texture_rect(WALL, Rect2(foot.position + Vector2(width * i, 0), Vector2(width, foot.size.y)), false)
	_prop(COLUMN, foot.position + Vector2(17, 67), 95)
	_prop(_pick([COLUMN, ROCK]), foot.end - Vector2(18, -3), 80)
	for x in range(0, int(rect.size.x), 45):
		_prop(_pick([BUSH, GRASS, GRASS, LUPINE]), foot.position + Vector2(x, rng.randf_range(62, 75)), rng.randf_range(18, 46))

func _camp(p: Vector2) -> void:
	_prop(BLOSSOM, p + Vector2(-176, -47), 184)
	_prop(BUSH, p + Vector2(-234, -24), 57)
	_prop(TENT, p + Vector2(-86, -28), 129)
	_prop(CART, p + Vector2(-160, 57), 75)
	_prop(FIRE, p + Vector2(63, 63), 53)
	_prop(SIGN, p + Vector2(169, -62), 65)
	_prop(DAISY, p + Vector2(194, -56), 25)
	_prop(LUPINE, p + Vector2(-196, 65), 32)
	_prop(DAISY, p + Vector2(-65, 140), 28)
	_prop(GRASS, p + Vector2(-32, 141), 20)
