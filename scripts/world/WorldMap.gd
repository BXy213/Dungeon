@tool
extends Node2D

const Layout = preload("res://scripts/world/WorldLayout.gd")
const Scenery = preload("res://scripts/world/MeadowScenery.gd")
const GROUND = preload("res://art/environment/meadow.gdshader")
const MASK_STEP := 8

func _ready() -> void:
	build_map()

func build_map() -> void:
	if has_node("Terrain"):
		return
	var terrain := Node2D.new()
	terrain.name = "Terrain"
	add_child(terrain)
	var mask := Image.create_empty(int(Layout.MAP_SIZE.x / MASK_STEP), int(Layout.MAP_SIZE.y / MASK_STEP), false, Image.FORMAT_R8)
	mask.fill(Color.WHITE)
	for road in Layout.roads():
		for i in range(road.size() - 1):
			_paint_trail(mask, road[i], road[i + 1], 62)
	_paint_trail(mask, Layout.SPAWN, Layout.SPAWN, 136)
	var scenery := Scenery.new()
	for point in $Encounters.get_children():
		if point is EncounterPoint:
			_paint_trail(mask, point.position, point.position, 115)
			if point.config:
				scenery.camps[point.position] = point.config.is_final_objective

	var ground := ShaderMaterial.new()
	ground.shader = GROUND
	ground.set_shader_parameter("grass", preload("res://art/environment/meadow_grass.png"))
	ground.set_shader_parameter("path", preload("res://art/environment/meadow_path.png"))
	ground.set_shader_parameter("trail_field", ImageTexture.create_from_image(mask))
	ground.set_shader_parameter("map_size", Layout.MAP_SIZE)
	for y in range(3):
		for x in range(3):
			var chunk := ColorRect.new()
			chunk.name = "Chunk_%d_%d" % [x, y]
			chunk.position = Vector2(x, y) * Layout.CHUNK_SIZE
			chunk.size = Layout.CHUNK_SIZE
			chunk.material = ground
			chunk.mouse_filter = Control.MOUSE_FILTER_IGNORE
			chunk.z_index = -20
			terrain.add_child(chunk)
	scenery.name = "MeadowScenery"
	scenery.z_index = -10
	scenery.trails = mask
	terrain.add_child(scenery)
	for rect in Layout.obstacles():
		var body := StaticBody2D.new()
		body.position = rect.position
		body.collision_layer = 1
		body.collision_mask = 0
		terrain.add_child(body)
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = rect.size
		shape.shape = box
		shape.position = rect.size * 0.5
		body.add_child(shape)

## Signed distance, encoded over +/-64 units. Min blends junctions and clearings
## without drawing overlapping road edges or regenerating paths per chunk.
func _paint_trail(mask: Image, a: Vector2, b: Vector2, radius: float) -> void:
	var bounds := Rect2(a, Vector2.ZERO).expand(b).grow(radius + 64)
	var step := Vector2.ONE * MASK_STEP
	var first := Vector2i((bounds.position / step).floor()).max(Vector2i.ZERO)
	var last := Vector2i((bounds.end / step).ceil()).min(mask.get_size())
	for y in range(first.y, last.y):
		for x in range(first.x, last.x):
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) * step
			var nearest := a if a == b else Geometry2D.get_closest_point_to_segment(p, a, b)
			var field := (p.distance_to(nearest) - radius) / 128.0 + 0.5
			if field < mask.get_pixel(x, y).r:
				mask.set_pixel(x, y, Color(maxf(field, 0), 0, 0))
