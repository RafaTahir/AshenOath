extends Node3D

const Props = preload("res://scripts/builders/novel/tabletop.gd")
const FLAG := "bog_core_fate"
var _state: Node

static func install(apothecary: Area3D, state: Node) -> void:
	if not is_instance_valid(apothecary) or not is_instance_valid(state): return
	var counter := apothecary.get_node_or_null("GreyfenSocialFurniture") as MeshInstance3D
	if counter == null or counter.mesh == null or not counter.mesh.has_meta("counter_height"): return
	if counter.has_node("PreservedFragment"): return
	var display := new()
	display.name = "PreservedFragment"
	display._state = state
	# The front row of bottles is at z=0.30. Mira's drying rack and working
	# hands are behind this spot, at z=-0.54 and z=-0.68 respectively.
	display.position = Vector3(-0.61, float(counter.mesh.get_meta("counter_height")), -0.06)
	counter.add_child(display)

func _enter_tree() -> void:
	hide()
	_state.state_changed.connect(_state_changed)
	_sync.call_deferred()

func _exit_tree() -> void:
	if is_instance_valid(_state) and _state.state_changed.is_connected(_state_changed):
		_state.state_changed.disconnect(_state_changed)

func _state_changed(changes: Dictionary) -> void:
	var flags: Dictionary = changes.get("flags", {})
	if changes.has("*") or flags.has("*") or flags.has(FLAG): _sync()

func _sync() -> void:
	if not is_inside_tree() or not is_instance_valid(_state): return
	visible = str(_state.get_flag(FLAG, "")) == "preserved"
	if not visible or has_node("ClosedWrapping"): return
	var packed := Props.keepsake("oren_crow", "wrapped")
	if packed == null: return
	var fold := packed.instantiate() as Node3D
	var cloth := fold.get_node_or_null("FoldedGreyCloth") as MeshInstance3D
	if cloth == null or cloth.mesh == null:
		fold.free()
		return
	fold.name = "ClosedWrapping"
	# Lay the same parcel from the clearing on the counter, folds facing up.
	fold.rotation = Vector3(-PI * 0.5, 0.12, 0)
	fold.scale = Vector3(2.7, 2.4, 4.5)
	var bounds := fold.transform * cloth.transform * cloth.get_aabb()
	fold.position = Vector3(-bounds.get_center().x, 0.001 - bounds.position.y, -bounds.get_center().z)
	add_child(fold)

## Called only when the player explicitly reads the nearby drying-jar labels.
static func visible_at_counter(game: Node) -> bool:
	if game.current_zone_id != "greyfen" or not is_instance_valid(game.zone_root) or not is_instance_valid(game.player): return false
	var counter: Node = game.zone_root.find_child("mira_apothecary", true, false)
	if counter == null: return false
	var cloth := counter.get_node_or_null("GreyfenSocialFurniture/PreservedFragment/ClosedWrapping/FoldedGreyCloth") as MeshInstance3D
	if cloth == null or not cloth.is_visible_in_tree(): return false
	var camera := cloth.get_viewport().get_camera_3d()
	var point := cloth.to_global(cloth.get_aabb().get_center())
	if camera == null or not camera.is_position_in_frustum(point): return false
	if not Engine.is_in_physics_frame() and ProjectSettings.get_setting("physics/3d/run_on_separate_thread", false): return false
	# The stall's fitted bottles and timber use the camera-clearance layer.
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, point, 1 | (1 << 6), [game.player.get_rid()])
	ray.hit_from_inside = true
	return cloth.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
