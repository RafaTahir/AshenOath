extends RefCounted

const ART := "res://assets/narrative_props/field/willow_hands.tscn"
const Dressing := preload("res://scripts/views/kael_mira_dressing.gd")
const Cast := preload("res://scripts/views/novel/field_cast.gd")
const PLACE := Vector3(.015,0,.945)

static func available() -> bool:
	return ResourceLoader.exists(ART,"PackedScene")

static func place(root: Node3D, ground: Node3D, game: Node) -> void:
	if not is_instance_valid(ground) or not available(): return
	var cast := load(ART) as PackedScene
	if cast==null: return
	var pair := cast.instantiate() as Node3D
	root.add_child(pair)
	pair.global_transform = ground.global_transform.translated_local(PLACE)
	var mira := pair.get_node("Mira") as MeshInstance3D
	var hand := pair.get_node("MirasFingersAtTheGraves") as Marker3D
	hand.position = mira.mesh.get_meta("contact")
	var settings: Node = game.input_router.settings_manager
	var still := is_instance_valid(settings) and bool(settings.settings.get("reduced_motion",false))
	pair.set_meta("still",still)
	_dress_kael(pair.get_node("Kael") as MeshInstance3D,game.player)
	# A nearby live Mira can be seen from the reverse angle in Greyfen. Only
	# borrow her rendered skin while this authored likeness occupies her place.
	var resident := Cast.resident(game.zone_root,"mira")
	if is_instance_valid(resident) and resident.is_visible_in_tree() and resident.global_position.distance_squared_to(pair.global_position)<6.25:
		var body := resident.find_child("C03_MotionFittedAssembly",true,false) as MeshInstance3D
		if body != null and body.is_visible_in_tree():
			var masked := {}
			var clothing := body.find_children("*","GeometryInstance3D",true,false)
			clothing.append(body)
			for item in clothing:
				var visual := item as GeometryInstance3D
				if visual.layers == 0: continue
				masked[weakref(visual)] = visual.layers
				visual.layers = 0
			pair.tree_exiting.connect(_restore_layers.bind(masked), CONNECT_ONE_SHOT)
	pose(root,0.0)

static func _restore_layers(masked: Dictionary) -> void:
	for ref: WeakRef in masked:
		var visible_part := ref.get_ref() as GeometryInstance3D
		if is_instance_valid(visible_part) and visible_part.layers == 0:
			visible_part.layers = int(masked[ref])

static func pose(root: Node3D, progress: float) -> void:
	var pair := root.get_node_or_null("BesideTheGraves")
	if pair==null: return
	var mira := pair.get_node("Mira") as MeshInstance3D
	# Kael stays in exactly the same stance as her hand arrives, rests, and
	# draws back. The director supplies the clock, including manual pauses.
	var touch := 1.0 if pair.get_meta("still",false) else smoothstep(.10,.40,progress)*(1.0-smoothstep(.65,.94,progress))
	mira.set_blend_shape_value(0,touch)

static func _dress_kael(kael: MeshInstance3D, player: Node3D) -> void:
	var first := int(kael.mesh.get_meta("left_dressing_first"))
	var stage := Dressing.current_stage(player)
	var hidden: Material = null
	var pack := player.find_child("TravellingPack",true,false) as MeshInstance3D
	var surfaces: Vector2i = kael.mesh.get_meta("pack_surfaces")
	for index in kael.mesh.get_surface_count():
		var inactive_dressing := index>=first and index-first>=stage
		var resting_pack := (pack==null or not pack.visible) and index>=surfaces.x and index<surfaces.x+surfaces.y
		if not inactive_dressing and not resting_pack: continue
		if hidden==null:
			var shader := Shader.new()
			# A constant discard loses its fragment output on WebGL. Keep the covered surface invisible.
			shader.code="shader_type spatial; render_mode unshaded, depth_draw_never; uniform bool covered = true; void fragment() { if (covered) { discard; } }"
			var covered := ShaderMaterial.new()
			covered.shader=shader
			hidden=covered
		kael.set_surface_override_material(index,hidden)
