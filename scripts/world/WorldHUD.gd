extends Control

const Layout = preload("res://scripts/world/WorldLayout.gd")
var world: Node
var title: Label
var status: Label
const MAP_RECT := Rect2(26, 52, 180, 144)
var frame := UIStyleFactory.frame()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var map_title := Label.new()
	map_title.position = Vector2(26, 22)
	map_title.text = "晴风草甸"
	map_title.add_theme_font_size_override("font_size", 16)
	add_child(map_title)
	title = Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	add_child(title)
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	title.position = Vector2(size.x - 366, 23)
	title.size = Vector2(221, 28)
	status = Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(status)
	status.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	status.position = Vector2(size.x - 366, 50)
	status.size = Vector2(221, 28)

func refresh() -> void:
	if not is_instance_valid(world) or not world.initialized:
		return
	var point: EncounterPoint = world.nearest_encounter()
	if point:
		title.text = "%s  /  威胁 %d" % [point.config.display_name, point.config.threat_level]
		title.add_theme_color_override("font_color", threat_color(point.config.threat_level))
		match point.state:
			EncounterPoint.State.CLEARED: status.text = "已清除"
			EncounterPoint.State.LEASHING: status.text = "敌人正在撤回营地"
			EncounterPoint.State.ACTIVE: status.text = "剩余敌人 %d" % (point.enemies.size() + point.pending_spawns)
			_: status.text = "尚未清除"
	else:
		title.text = "边境遗迹"
		title.add_theme_color_override("font_color", UIStyleFactory.JADE)
		status.text = "安全营地" if world.player.global_position.distance_to(Layout.SPAWN) < 500 else "荒野"
	queue_redraw()

func map_position(value: Vector2) -> Vector2:
	return MAP_RECT.position + value / Layout.MAP_SIZE * MAP_RECT.size

func threat_color(level: int) -> Color:
	if level >= 5:
		return Color("ae3234")
	return Color("995119") if level >= 3 else Color("156859")

func _draw() -> void:
	draw_style_box(frame, Rect2(16, 16, 200, 190))
	draw_style_box(frame, Rect2(size.x - 366, 18, 221, 67))
	draw_rect(MAP_RECT.grow(2), Color("ae9360"))
	draw_rect(MAP_RECT, Color("c3d3b6"))
	var north := Vector2(195, 33)
	draw_colored_polygon(PackedVector2Array([north + Vector2(0, -10), north + Vector2(6, 7), north + Vector2(0, 4), north + Vector2(-6, 7)]), UIStyleFactory.JADE)
	if not is_instance_valid(world) or not world.initialized:
		return
	for coord in world.world_state.discovered_chunks:
		draw_rect(Rect2(map_position(Vector2(coord) * Layout.CHUNK_SIZE), MAP_RECT.size / 3), Color("9ac585"))
	for road in Layout.roads():
		var line := PackedVector2Array()
		for p in road:
			line.append(map_position(p))
		draw_polyline(line, Color("937951"), 3.5, true)
		draw_polyline(line, Color("fff0ba"), 2, true)
	for point in world.encounters:
		if not point.record.discovered and not point.config.is_final_objective:
			continue
		var color := Color("6d8561") if point.record.cleared else threat_color(point.config.threat_level)
		var p := map_position(point.global_position)
		draw_circle(p, 6, UIStyleFactory.PAPER)
		draw_circle(p, 5 if point.config.is_final_objective else 3.5, color)
		if point.config.is_final_objective:
			draw_arc(p, 8, 0, TAU, 20, color, 2, true)
	draw_circle(map_position(Layout.SPAWN), 4, UIStyleFactory.JADE)
	var pos := map_position(world.player.global_position)
	draw_circle(pos, 6, UIStyleFactory.INK)
	draw_circle(pos, 4.5, Color.WHITE)
	draw_circle(pos, 3, Color("328bd6"))
