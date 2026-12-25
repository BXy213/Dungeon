extends SceneTree

# Run at 60 physics ticks per second. With a renderer, also save selected
# moments from the same attacks. Pass -- --record for the intervening frames.
var capture_dir := "res://.godot/world-qa/combat/"
var capture_stride := 2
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
		if rendered and ((recording and frame % capture_stride == 0) or (still != "" and i == ticks - 1)):
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			if still != "" and i == ticks - 1:
				if image.save_png(capture_dir + still + ".png") != OK:
					failures += 1
			if recording and frame % capture_stride == 0:
				if image.save_png(capture_dir + "frame-%04d.png" % frame) != OK:
					failures += 1
		frame += 1

func _projectile(id: StringName) -> Area2D:
	for effect in effects.get_children():
		if effect is Area2D and effect.visual_id == id:
			return effect
	return null

func _run() -> void:
	quit()

func setup_arena(zoom := 2.0) -> void:
	rendered = DisplayServer.get_name() != "headless"
	if rendered:
		DirAccess.make_dir_recursive_absolute(capture_dir)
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
	camera.zoom = Vector2.ONE * zoom
	scene.add_child(camera)
	camera.make_current()
	await _step(4)
	recording = "--record" in OS.get_cmdline_user_args()
	frame = 0
