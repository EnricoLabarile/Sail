extends Node3D
## THE INK SPAWNER (Enrico, Dec 2026, a test): scatters ink pots on the sea when the level starts. Charting the
## fog costs ink (fog.gd); the pots are where it comes from. Each pot is an ordinary pickup (pickup.tscn) of
## ink.tres (`to_ink`): the magnet pulls it in and `count` ink goes into the bar.
## The pots lie under the fog like everything else, so they're found by sailing near them.
## When one is taken, another appears somewhere else at random (`refill`), so there are always `pot_count`.
## (In Unreal: a spawner actor that scatters pickup Blueprints at BeginPlay.)
##
## One in the Overworld (Gameplay/InkSpawner). Its numbers are below, in the Inspector.

const PICKUP_SCENE := preload("res://Assets/Items/pickup/pickup.tscn")
const INK_ITEM := preload("res://Assets/Inventory/items/ink.tres")

@export var pot_count := 120          # pots on the sea at once (the map is 1008 m a side: about one every 90 m)
@export var ink_per_pot := 200        # ink in each pot (fog.gd: a full bar is MAX_INK)
@export var refill := true            # a pot taken → a new one somewhere else
@export var shore_margin := 4.0       # metres of water a pot keeps round it (so it's never against a coast)
@export var edge_margin := 20.0       # metres a pot keeps from the map's edge


func _ready() -> void:
	# The islands' collisions must be in the physics world before Land.is_land can see them: wait for it.
	await get_tree().physics_frame
	await get_tree().physics_frame
	for i in pot_count:
		spawn_pot()


## One pot at a random spot of open water (20 tries; if they all land on land, no pot this time).
func spawn_pot() -> void:
	var half := Land.WORLD_SIZE / 2.0 - edge_margin
	for attempt in 20:
		var spot := Vector3(randf_range(-half, half), 0.0, randf_range(-half, half))
		if is_open_water(spot):
			var pot := PICKUP_SCENE.instantiate()
			pot.item = INK_ITEM
			pot.count = ink_per_pot
			add_child(pot)
			pot.global_position = spot
			if refill:
				pot.taken.connect(_on_pot_taken)
			return


## Water at the spot and all round it, `shore_margin` metres away (north, south, east, west).
func is_open_water(spot: Vector3) -> bool:
	if Land.is_land(spot):
		return false
	for side in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		if Land.is_land(spot + side * shore_margin):
			return false
	return true


## A pot was taken: another one somewhere else (deferred: the old one is still being freed).
func _on_pot_taken(_pot: Node3D) -> void:
	spawn_pot.call_deferred()
