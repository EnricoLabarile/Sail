@tool
@icon("res://Assets/NPCs/npc/npc_icon.svg")
extends Node3D
## AN NPC you can talk to. Not drawn yet (Enrico: the look comes later): this node is its place, its pivot.
##
## How it works:
##   1. the boat comes within `talk_radius`: a speech bubble fades in above it and bobs up and down, to catch
##      the eye; she sails away without stopping: it fades out and nothing happens;
##   2. the interaction button (Assets/UI/interaction_button, in the middle of the wheel) shows a speech bubble; a
##      tap on it starts the talk (Enrico, Nov 2026: no anchor needed, nothing starts by itself). The talk box
##      (Assets/UI/talk_box) is a speech bubble over its head (Enrico, Dec 2026: like A Short Hike, crisp, not
##      dithered), `bubble_height` metres up, with `speaker_name` on a tab and the `lines`, one page at a time, typed
##      out letter by letter; a tap on the interaction button goes on to the next page;
##   3. after the last page a tap closes it. Until she leaves the radius it won't start again; out and back in, it can.
## It's a monologue: the player only reads and taps, no choices.
##
## To place one: instance npc.tscn under NPCs in Overworld (like placing a Blueprint), move it, and fill in
## the Inspector: its name, its portrait and its lines (each entry of `lines` is one page; inside a page you can
## go to a new line as often as you like). In the editor a disc shows `talk_radius`.
## (In Unreal: an actor with a sphere trigger and a widget popping up over it, plus the dialogue data on it.)
##
## TOWED NPCs (Enrico: e.g. a castaway on a raft, raft_npc.tscn): give it a `Towable` child (the component,
## Assets/Items/towable/towable.gd) and connect its signals to the three functions at the bottom (on_grabbed,
## on_released, on_delivered: raft_npc.tscn does it). While it's towed it doesn't count as "near" (no speed limit, no
## talk, no bubble); once a TowGoal has taken it, it says `lines_after_delivery` instead, and she can talk to it again
## right there (drop the anchor).
## THE REWARD (Enrico, Nov 2026): once she has heard those last lines (the talk after the delivery is closed), it
## drops `reward_count` of `reward_item` on the water next to it (a pickup, which flies to the boat like any other:
## coins by default, 5) and, with `leave_after_reward`, it's gone from the game: its job is done.

## For the EventTrigger (Assets/Quests/event_trigger): sent when this thing's job is done (a talk with it ended).
signal done

## The name shown in the talk box.
@export var speaker_name := "Stranger"
## A portrait of it (not shown for now: the talk is a speech bubble over its head, with no room for a picture).
@export var portrait: Texture2D
## How high over its pivot the talk's speech bubble points its tail, in metres (put it just above its head).
@export var bubble_height := 3.3
## What it says: each entry is one page, shown one after the other (a tap on the interaction button for the next).
@export_multiline var lines: Array[String] = ["Hello, sailor."]
## What it says once it has been towed to its goal (only for a towed NPC; empty = the same lines as before).
@export_multiline var lines_after_delivery: Array[String] = []
## How close the boat must come, in metres, for the bubble to show and for the anchor to start the talk.
@export var talk_radius := 15:
	set(value):
		talk_radius = value
		_fit_radius()

@export var bob_height := 0.4      # metres the bubble goes up and down
@export var bob_speed := 1.5       # bobs a second
@export var fade_time := 0.3       # seconds to fade in or out
## The bubble shown while it has news for the player (show_news): a "!" instead of the dots. Repaint it as you like.
## Carried by the current once the hook lets it go (Enrico: the castaway on the raft drifts away if she unhooks it).
## Off for NPCs that stay put. It drifts only after it has been towed and let go, never before (so it's where it was
## placed when she finds it) and never once a TowGoal has taken it (it's safe there).
@export var drifts_with_current := false
@export var news_picture: Texture2D = preload("res://Assets/NPCs/npc/bubble_news.png")
## Can it be heard again? (Enrico, Nov 2026: A SIGN, Assets/NPCs/sign/sign.tscn, is an NPC with this on.) Once heard its
## bubble stays off, as for anyone, but a tap on the interaction button (a plain speech bubble, no glint) reads it
## again. Off: once heard, nothing more to say until it has news.
@export var read_again := false

@export_group("Reward after delivery")
## What it drops once it has been towed to its goal and she has heard it (drag any item's .tres here: coins.tres,
## bomb.tres, hook.tres…; empty = nothing).
@export var reward_item: ItemData = preload("res://Assets/Inventory/items/coins.tres")
## How many: coins in the purse, or things in the hold.
@export var reward_count := 5
## Gone from the game once it has given its reward (off: it stays where the goal took it).
@export var leave_after_reward := true
@export_group("")

const Pickup := preload("res://Assets/Items/pickup/pickup.gd")   # for Pickup.loot_spot (a spot of water near it)

var boat_near := false             # is the boat inside talk_radius now?
var talking := false               # is the talk box showing this NPC's lines now?
var bubble_alpha := 0.0            # 0 = bubble hidden, 1 = fully shown
var bubble_rest_y := 0.0           # the bubble's height as placed in npc.tscn (it bobs round it)
var time := 0.0
var towed := false                 # is the hook dragging it now? (then the boat doesn't count as near)
var has_news := false              # something happened (show_news): the "!" bubble shows, from afar too, until she talks to it
var drifting := false             # let go by the hook (drifts_with_current): the current carries it now
var delivered := false             # a TowGoal has taken it: after the next talk it gives its reward
var usual_picture: Texture2D       # the bubble's own picture from npc.tscn (the dots), put back when the news is heard

@onready var bubble: MeshInstance3D = $Bubble
@onready var sensor: Area3D = $Sensor


func _ready() -> void:
	_fit_radius()
	bubble_rest_y = bubble.position.y
	if Engine.is_editor_hint():
		_make_editor_disc()
		return
	bubble.material_override = bubble.material_override.duplicate()   # its own copy: each NPC fades on its own
	usual_picture = bubble.material_override.get_shader_parameter("albedo_texture")
	_set_bubble_alpha(0.0)
	set_process(false)    # nothing to do until the boat comes near (the sensor switches it on: see _wake)
	set_physics_process(false)    # no drifting until the hook lets it go (on_released)
	# The boat's SpotSensor (a small Area3D on the "sensors" layer) entering or leaving the radius tells us,
	# as with the fishing spots: no checks every frame.
	sensor.area_entered.connect(_on_sensor_entered)
	sensor.area_exited.connect(_on_sensor_exited)


func _process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	# The bubble shows while the boat is near and no talk is going on; it fades in and out.
	# With news it shows wherever the boat is (so she notices it from afar), until the talk starts.
	var want := 1.0 if (boat_near and not talking and not _talked_to()) else 0.0
	if has_news and not towed:
		want = 1.0
	bubble_alpha = move_toward(bubble_alpha, want, dt / fade_time)
	if bubble_alpha <= 0.0:
		bubble.visible = false
		if want == 0.0:
			set_process(false)    # faded away and nobody near: rest until the sensor wakes it again
		return
	bubble.visible = true
	_set_bubble_alpha(bubble_alpha)
	# Bob up and down: sin goes smoothly from -1 to 1 and back, bob_speed times a second.
	time += dt
	bubble.position.y = bubble_rest_y + sin(time * bob_speed * TAU) * bob_height


## Let go by the hook (drifting): every physics frame the current (the Wind autoload's, Wind.current(), downwind)
## carries it, as it does the boat, a burning bomb and a dead imp. Its Sensor moves with it, so the speech bubble and
## the talk follow it. It stops where the next step would be on land: it washes up against the shore.
## (Physics frames: its Towable child switched its physics interpolation on, so it's drawn smoothly.)
func _physics_process(dt: float) -> void:
	if Engine.is_editor_hint() or not drifting:
		return
	Wind.drift(self, dt)

# ---- the boat ----

func _on_sensor_entered(area: Area3D) -> void:
	var boat := area.get_parent()
	if towed:
		return                            # being dragged by her: she's always near, that doesn't count
	if boat != null and boat.is_in_group("player_boat"):
		boat_near = true
		boat.set_near_npc(self, true)     # the interaction button shows the speech bubble
		set_process(true)                 # the bubble fades in (and bobs) every frame from now


func _on_sensor_exited(area: Area3D) -> void:
	var boat := area.get_parent()
	if boat != null and boat.is_in_group("player_boat"):
		boat_near = false
		boat.set_near_npc(self, false)
		set_process(true)                 # the bubble fades out, then _process switches itself off


## A tap on the interaction button while she's in our radius (interaction_button.gd, through boat.npc_to_talk_to):
## start talking.
func start_talk() -> void:
	if towed or not boat_near or talking or lines.is_empty():
		return
	if _talked_to() and not read_again:
		return                            # already heard: only a sign (read_again) can be read once more
	var talk_box := get_tree().get_first_node_in_group("talk_box")
	if talk_box == null:
		push_error("npc.gd: no talk box in the level (the group \"talk_box\", Assets/UI/talk_box in ui_layout.tscn)")
		return
	talking = true
	clear_news()                          # she's come to hear it: back to the usual bubble
	talk_box.open(speaker_name, portrait, lines, _on_talk_finished, self, bubble_height)


## The talk box was closed after the last page: tell the boat (Enrico: the interaction button stops showing the speech bubble until
## she leaves our radius), and let the bubble over our head fade out (we've had our say).
func _on_talk_finished() -> void:
	talking = false
	var boat := Boat.current
	if boat:
		boat.done_talking_with(self)
	set_process(true)                     # the bubble fades out
	done.emit()                           # before a reward, which may free it
	if delivered:
		give_reward()                     # brought to its goal and heard: the reward, and maybe goodbye


## Its thanks (Enrico): `reward_count` of `reward_item` dropped as one pickup on the water a few metres from it (the
## magnet brings it to the boat); then, with leave_after_reward, it leaves the game.
func give_reward() -> void:
	delivered = false                     # once only
	if reward_item != null and reward_count > 0:
		var pickup: Node3D = preload("res://Assets/Items/pickup/pickup.tscn").instantiate()
		pickup.item = reward_item
		pickup.count = reward_count
		get_parent().add_child(pickup)    # into the level, not into the NPC (it stays when the NPC goes)
		pickup.global_position = Pickup.loot_spot(global_position, 3.0)
	if leave_after_reward:
		leave()


## Gone for good: the boat forgets it (no speech bubble on the interaction button, no speed limit), then it's freed.
func leave() -> void:
	var boat := Boat.current
	if boat:
		boat.set_near_npc(self, false)
		boat.forget_talk_with(self)
	queue_free()


## Has the boat already heard what we have to say? (boat.gd keeps the list; it forgets us only when we have news.)
func _talked_to() -> bool:
	var boat := Boat.current
	return boat != null and boat.has_talked_to(self)


# ---- news ----

## Something happened that the player should come and hear about (a TowGoal took it, a quest moved on…): the bubble
## over its head shows a "!" (news_picture) and stays up wherever the boat is, until she starts talking to it.
## Anything can call it (like a Blueprint event other actors call on an NPC).
func show_news() -> void:
	has_news = true
	# Something new to say: the boat no longer counts us as heard, wherever she is (near: the speech bubble shows on
	# the interaction button at once; far: when she comes back).
	var boat := Boat.current
	if boat:
		boat.forget_talk_with(self)
	_set_bubble_picture(news_picture)
	set_process(true)                     # the bubble fades in and bobs, even with the boat far away


## The news has been heard (the talk started): the usual bubble again.
func clear_news() -> void:
	has_news = false
	_set_bubble_picture(usual_picture)


# ---- towed (connect its Towable child's signals to these: raft_npc.tscn does it) ----

## The hook took it: as if she had sailed out of its radius (no speed limit, no talk, the bubble fades).
func on_grabbed(_boat: Node3D) -> void:
	towed = true
	_stop_drifting()                      # the rope moves it now
	var boat := Boat.current
	if boat and boat_near:
		boat.set_near_npc(self, false)
	boat_near = false
	set_process(true)                     # the bubble fades out


## Let go: if she's inside its radius, she's near again (the interaction button shows the speech bubble: a tap to talk).
## No talk starts by itself here: she's already beside it.
func on_released() -> void:
	towed = false
	if drifts_with_current:
		drifting = true                   # the current takes it away (_physics_process)
		set_physics_process(true)
	for area in sensor.get_overlapping_areas():
		var boat := area.get_parent()
		if boat != null and boat.is_in_group("player_boat"):
			boat_near = true
			boat.set_near_npc(self, true)
	set_process(true)


## A TowGoal took it: from now on it says lines_after_delivery, she may talk to it again at once, and the "!" bubble
## tells her there's something to hear (show_news).
func on_delivered(_goal: Node3D) -> void:
	_stop_drifting()                      # safe at the goal: it stays there (released came just before this)
	delivered = true                      # after the next talk: the reward (give_reward)
	if not lines_after_delivery.is_empty():
		lines = lines_after_delivery
	show_news()                           # it has something new to say (show_news makes the boat forget the old talk)


# ---- helpers ----

## The current no longer carries it.
func _stop_drifting() -> void:
	drifting = false
	set_physics_process(false)


func _set_bubble_picture(picture: Texture2D) -> void:
	var material: ShaderMaterial = bubble.material_override   # curved_unlit.gdshader (it bends with the curved world)
	material.set_shader_parameter("albedo_texture", picture)


func _set_bubble_alpha(alpha: float) -> void:
	var material: ShaderMaterial = bubble.material_override
	material.set_shader_parameter("albedo_color", Color(1.0, 1.0, 1.0, alpha))


## The sensor's cylinder (and the editor's disc) follow talk_radius.
func _fit_radius() -> void:
	var shape_node := get_node_or_null("Sensor/Shape") as CollisionShape3D
	if shape_node and shape_node.shape is CylinderShape3D:
		shape_node.shape.radius = talk_radius
	if _editor_disc:
		_editor_disc.scale = Vector3(talk_radius, 1.0, talk_radius)


# ---------- In the editor only: talk_radius drawn as a disc on the water ----------

var _editor_disc: MeshInstance3D

func _make_editor_disc() -> void:
	# A flat yellow cylinder, see-through, 1 m across, scaled to the radius. Made in code with no owner, so it's
	# not saved in the scene and never appears in the game.
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.0
	mesh.height = 0.05
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.82, 0.4, 0.3)
	material.render_priority = 10       # drawn after the sea and everything else, never hidden by it from afar
	material.no_depth_test = true       # and on top of the land, so it can be spotted from anywhere
	mesh.material = material
	_editor_disc = MeshInstance3D.new()
	_editor_disc.mesh = mesh
	_editor_disc.position.y = 0.1
	add_child(_editor_disc)
	_fit_radius()
