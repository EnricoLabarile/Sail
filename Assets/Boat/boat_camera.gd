extends Camera3D
## THE BOAT'S CAMERA: everything about how the game is looked at, in one place. It sits on the Camera3D node
## inside boat.tscn (like a Camera Component with its own Blueprint logic in Unreal), and boat.gd only talks
## to it through two calls: shake() when she takes damage, jump_to_boat() when she's put back home.
##
## What it does:
##   - it looks at her from the south, tilted (tilt_deg), always the same way up: it doesn't turn with her
##     (like a spring arm that doesn't inherit rotation);
##   - it follows her loosely: a dead zone round the point it looks at (focus); while she stays in it the
##     camera stays still; out of it, the camera glides after her until she's back on the zone's edge;
##   - it shakes when she's hurt (h_offset / v_offset: they move the picture, not the camera, so the
##     following isn't disturbed);
##   - it carries the ink outline round the boat (boat_outline.gdshader), a screen effect in front of it.

@export var tilt_deg := 30         # the camera's tilt from straight down (the prototype's BOAT_TILT look)
# How far it sits from her, along the way it looks, in metres (perspective: further = more sea in view). It's
# set at start and then eased by update_zoom between distance_sailing and distance_anchored, so the number typed
# here is only where it would be before the first frame.
@export var distance := 120
# The zoom (Enrico): the distance eases between these two, further out while she sails, closer at anchor or tied up.
@export var distance_sailing := 120     # metres back while she sails
@export var distance_anchored := 120     # metres back while she's at anchor or tied up at a pier
@export var zoom_speed := 2             # how quickly it eases from one to the other (higher = quicker)
@export var dead_zone := 3        # metres she can move before the camera follows (0 = always follow)
@export var follow_speed := 9      # how quickly it catches up once she's out (higher = quicker)
@export var shake_strength := 0.5    # metres the view jumps about at first, when she's hurt
@export var shake_time := 0.3        # seconds the shake lasts, dying away
@export var outline_width := 1.5     # the ink outline round her, in phone points (0 = no outline)
## THE CURVED WORLD in the materials (Enrico, Dec 2026, Animal Crossing's "rolling log"): how much the world bends
## away north and south of the point the camera looks at. Metres of drop for every metre squared: at 0.004 the ground
## 50 m away is 10 m lower. 0 = flat. It's the Shader Global "world_curve", which every world shader reads through
## Assets/Post_Process/curved_world/curved_world.gdshaderinc; set here when the game starts (and live, from the
## Remote tree), while in the editor it stays 0 so the scenes are edited flat. Only the look bends.
@export_range(0.0, 0.02, 0.0005) var world_curve := 0.004:
	set(value):
		world_curve = value
		if is_inside_tree() and not Engine.is_editor_hint():
			RenderingServer.global_shader_parameter_set("world_curve", world_curve)
## Things just past the top of the screen come into view once the far ground drops, but Godot would skip drawing
## them, as it decides from where they are without the bend. So every model is told to count as this many metres
## bigger when Godot checks whether it's in view (extra_cull_margin): a bit more is drawn, nothing pops in.
@export var curve_cull_margin := 40.0

var focus := Vector3.ZERO            # the point on the water it looks at (it trails behind her)
var close_up_requests := 0           # how many things want the closer view now (a floating shop she's at, say)
var shake_left := 0.0                # seconds of shake left
var shake_now_strength := 0.5        # how strong the shake going on now started (shake() or shake_hard())
var shake_now_time := 0.3            # how long the shake going on now lasts

@onready var boat: Node3D = get_parent()   # the boat this camera belongs to (Camera3D is a child of Boat)


func _ready() -> void:
	top_level = true                 # it follows her position by itself, not her turning
	# It moves itself every drawn frame (here, in _process), so the physics interpolation is off for it: it
	# follows her smoothed position instead (boat_position()). See boat.gd's _ready.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	focus = boat.global_position     # it starts right over her
	distance = target_distance()     # it starts at the right distance, no easing at the very start
	add_outline()
	start_curve()


func _process(dt: float) -> void:
	follow(dt)
	update_zoom(dt)
	update_shake(dt)
	# From the south, tilted, looking at `focus`: up and back along the tilt by `distance`.
	var t := deg_to_rad(tilt_deg)
	global_position = focus + Vector3(0.0, cos(t), sin(t)) * distance
	global_rotation = Vector3(-(PI / 2.0 - t), 0.0, 0.0)
	# The curved world's middle: the point it looks at (the shaders bend round it).
	RenderingServer.global_shader_parameter_set("curve_focus", focus)


# ---- what the boat calls ----

## She took damage: the screen shakes for shake_time seconds, shake_strength strong.
func shake() -> void:
	shake_hard(shake_strength, shake_time)


## A shake of any strength and length (a bomb going off: bomb.gd). A weaker shake never cuts a stronger one
## short: if one is going on that's still stronger than this, it's left alone.
func shake_hard(strength: float, time: float) -> void:
	var strength_left_now := 0.0
	if shake_left > 0.0:
		strength_left_now = shake_now_strength * shake_left / shake_now_time
	if strength_left_now > strength:
		return
	shake_now_strength = strength
	shake_now_time = time
	shake_left = time
	Haptics.shake(strength, time)     # the phone buzzes with it (as in Project Ship)


## She was put somewhere else at once (back home): the camera jumps there too, no glide across the map.
func jump_to_boat() -> void:
	focus = boat.global_position


## Where she is ON SCREEN this frame: her position smoothed between two physics ticks (physics interpolation).
## She moves 60 times a second (in the physics); the screen is drawn at whatever pace the phone manages. Following
## her raw position, the view jumps forward two ticks on one frame and none on the next: choppy. Her smoothed
## position moves evenly with the time that really went by. (In Unreal: the Character Movement's smoothing.)
func boat_position() -> Vector3:
	return boat.get_global_transform_interpolated().origin


# ---- inside the camera ----

## The point it looks at trails after her: inside the dead zone it stays still, outside it glides toward her
## until she's back on the zone's edge.
func follow(dt: float) -> void:
	var her := boat_position()
	var off := her - focus   # from the camera's point to her
	off.y = 0.0
	if off.length() > dead_zone:
		var goal := her - off.normalized() * dead_zone   # puts her right on the edge
		focus = focus.lerp(goal, minf(1.0, follow_speed * dt))


## How far back it should be now: closer in at anchor (tied up at a pier counts as anchored too).
func target_distance() -> float:
	if boat.anchored or close_up_requests > 0:
		return distance_anchored
	return distance_sailing


## Something asks for the closer view (as at anchor) while she's near it (`on` true), or lets it go (`on` false).
## Counted, so two things asking at once don't cancel each other out. (Used by the floating shop's greeting area.)
func ask_close_up(on: bool) -> void:
	if on:
		close_up_requests += 1
	else:
		close_up_requests = maxi(0, close_up_requests - 1)


## Every frame the distance eases toward where it should be (a lerp: a share of the gap each frame), so dropping
## or weighing the anchor glides the view in or out instead of jumping.
func update_zoom(dt: float) -> void:
	distance = lerpf(distance, target_distance(), minf(1.0, zoom_speed * dt))


## The shake, every frame while it lasts: a random jump sideways and up/down, less and less as it dies away.
func update_shake(dt: float) -> void:
	if shake_left <= 0.0:
		h_offset = 0.0
		v_offset = 0.0
		return
	shake_left = maxf(0.0, shake_left - dt)
	var amount := shake_now_strength * shake_left / shake_now_time
	h_offset = randf_range(-amount, amount)
	v_offset = randf_range(-amount, amount)


## The ink outline round the boat (Assets/Boat/boat_outline.gdshader): a rectangle in front of the camera that
## the shader stretches over the whole screen. Made here in code (and not in the scene) so it doesn't cover the
## editor's view.
func add_outline() -> void:
	var outline := ShaderMaterial.new()
	outline.shader = load("res://Assets/Boat/boat_outline.gdshader")
	outline.render_priority = 1                 # drawn after the sea (0), so the line sits on the water
	outline.set_shader_parameter("outline_width", outline_width)
	var quad := QuadMesh.new()
	quad.material = outline
	var screen := MeshInstance3D.new()
	screen.mesh = quad
	screen.extra_cull_margin = 16384.0         # never skipped as "out of view" (the shader moves it)
	screen.position = Vector3(0.0, 0.0, -1.0)  # just in front of the camera
	add_child(screen)


## The curved world switched on (see world_curve): its strength sent to the shaders, and every model in the level,
## now and whenever one is added later (a bomb, a pickup…), told to count as bigger when Godot checks if it's in view.
func start_curve() -> void:
	RenderingServer.global_shader_parameter_set("world_curve", world_curve)
	RenderingServer.global_shader_parameter_set("curve_focus", focus)
	widen_culling(get_tree().root)
	get_tree().node_added.connect(_on_node_added)


## Every model under `node` (it and all inside it) counts as curve_cull_margin metres bigger for the in-view check.
func widen_culling(node: Node) -> void:
	if node is GeometryInstance3D:
		_widen(node)
	for child in node.get_children():
		widen_culling(child)


func _on_node_added(node: Node) -> void:
	if node is GeometryInstance3D:
		_widen(node)


func _widen(model: GeometryInstance3D) -> void:
	model.extra_cull_margin = maxf(model.extra_cull_margin, curve_cull_margin)

