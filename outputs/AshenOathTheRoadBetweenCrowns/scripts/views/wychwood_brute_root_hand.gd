extends RefCounted
## Called only for the native Wychwood Brute. Other M20 roles keep their
## original pair of hands. A missing streamed part leaves that body intact.

const BODY := "res://assets/characters/wychwood_brute_root_body.res"
const GRIP := "res://assets/characters/wychwood_brute_root_grip.res"
const GRAIN := "res://assets/characters/wychwood_brute_oathfire_grain.res"


class RootGrain extends MeshInstance3D:
	var fire := ShaderMaterial.new()
	var cooling: Tween

	func kindle(steady: bool, dimmed: bool) -> void:
		var was_hot := visible and cooling != null and cooling.is_running()
		if cooling != null: cooling.kill()
		visible = true
		# A second hit catches in the already exposed grain.
		var start_extent := float(fire.get_shader_parameter("extent")) if was_hot else 0.0
		var start_time := 0.52 * clampf(start_extent, 0.0, 1.0)
		draw_grain(start_time, steady, dimmed)
		cooling = create_tween()
		cooling.tween_method(draw_grain.bind(steady, dimmed), start_time, 2.25, 2.25 - start_time)
		cooling.tween_callback(hide)

	func draw_grain(t: float, steady: bool, dimmed: bool) -> void:
		var front := 1.06 if steady else 1.06 * smoothstep(0.0, 0.52, t)
		var warmth := (0.58 if dimmed else 1.0) * (1.0 - smoothstep(0.67, 1.58, t))
		var opacity := 1.0 - smoothstep(1.61, 2.25, t)
		if steady: opacity *= lerpf(0.32, 1.0, smoothstep(0.0, 0.32, t))
		fire.set_shader_parameter("extent", front)
		fire.set_shader_parameter("heat", warmth)
		fire.set_shader_parameter("opacity", opacity)


static func catch_oathfire(actor: Node3D, steady: bool, dimmed: bool) -> void:
	if int(actor.get_meta("wychwood_wave", -1)) != 4: return
	var hand := actor.find_child("WychwoodRootHand", true, false) as MeshInstance3D
	if hand == null or not hand.is_visible_in_tree(): return
	var grain := hand.get_node_or_null("OathfireInTheRoot") as RootGrain
	if grain == null:
		var rig := hand.get_node_or_null(hand.skeleton) as Skeleton3D
		if rig == null or not ResourceLoader.exists(GRAIN, "ArrayMesh"): return
		var fissures := load(GRAIN) as ArrayMesh
		if fissures == null: return
		grain = RootGrain.new()
		grain.name = "OathfireInTheRoot"
		grain.mesh = fissures
		grain.skin = hand.skin
		grain.layers = hand.layers
		grain.custom_aabb = hand.custom_aabb
		grain.visibility_range_end = hand.visibility_range_end
		grain.visibility_range_end_margin = hand.visibility_range_end_margin
		grain.visibility_range_fade_mode = hand.visibility_range_fade_mode
		grain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grain.fire.shader = preload("res://scripts/views/wychwood_brute_oathfire.gdshader")
		grain.material_override = grain.fire
		hand.add_child(grain)
		grain.skeleton = grain.get_path_to(rig)
	grain.kindle(steady, dimmed)


static func install(body: MeshInstance3D,rig: Skeleton3D) -> void:
	if body == null or body.mesh == null or body.skin == null or rig == null or body.has_node("WychwoodRootHand"): return
	if not ResourceLoader.exists(BODY,"ArrayMesh") or not ResourceLoader.exists(GRIP,"ArrayMesh"): return
	var variant := load(BODY) as ArrayMesh
	var hand := load(GRIP) as ArrayMesh
	if variant == null or hand == null or variant.get_surface_count() != body.mesh.get_surface_count(): return
	var materials: Array[Material] = []
	for i in body.mesh.get_surface_count(): materials.append(body.get_active_material(i))
	var addition := MeshInstance3D.new()
	addition.name="WychwoodRootHand"
	addition.mesh=hand
	addition.skin=body.skin
	addition.layers=body.layers
	addition.cast_shadow=body.cast_shadow
	addition.visibility_range_begin=body.visibility_range_begin
	addition.visibility_range_end=body.visibility_range_end
	addition.visibility_range_begin_margin=body.visibility_range_begin_margin
	addition.visibility_range_end_margin=body.visibility_range_end_margin
	addition.visibility_range_fade_mode=body.visibility_range_fade_mode
	addition.lod_bias=body.lod_bias
	addition.custom_aabb=body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(addition)
	addition.skeleton=addition.get_path_to(rig)
	body.mesh=variant
	for i in materials.size(): body.set_surface_override_material(i,materials[i])
