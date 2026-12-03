extends RefCounted

const Basin = preload("res://scripts/views/novel/anwens_porch_basin.gd")
const BASE := "res://assets/narrative_props/prologue/"
const SCENE := BASE+"shrine_porch.tscn"
const TO_KNOT := "Look at Anwen’s knot"
const CAPTION := "Oren holds up the crow. “I didn’t paint over the name.” Anwen’s basin strikes the post. Water washes across her shoes. Sella wipes the onion pastry from Oren’s chin."

static func available() -> bool:
	return ResourceLoader.exists(BASE+"oren_at_the_porch.res","ArrayMesh") and ResourceLoader.exists(BASE+"sella_at_the_porch.res","ArrayMesh") and ResourceLoader.exists(BASE+"shrine_porch_setting.res","ArrayMesh") and ResourceLoader.exists(SCENE,"PackedScene")

static func basin(setting: Node3D) -> Basin:
	return setting.get_node_or_null("BasinAtThePost") as Basin if is_instance_valid(setting) else null

static func frame(setting: Node3D) -> void:
	var keeper := basin(setting)
	if keeper != null and keeper.in_detail:
		keeper.frame()
		return
	var boy := setting.get_node("Oren") as MeshInstance3D
	var mother := setting.get_node("Sella") as MeshInstance3D
	var camera := setting.get_node("Shot") as Camera3D
	camera.fov = 43.
	var crow := setting.get_node("PaintedCrow") as Node3D
	crow.position=boy.mesh.get_meta("token_seat")
	var adult: Vector3=mother.mesh.get_meta("eyes")
	var child: Vector3=boy.mesh.get_meta("eyes")
	var thumb: Vector3=boy.mesh.get_meta("chin_mark")
	var focus := child.lerp(adult,.40).lerp(crow.position,.22)
	var lens := Vector3(.26,.065,1.).normalized()
	var size := camera.get_viewport().get_visible_rect().size
	if size.x<=0. or size.y<=0.: return
	camera.keep_aspect=Camera3D.KEEP_WIDTH if size.x<size.y else Camera3D.KEEP_HEIGHT
	var aspect := size.x/size.y
	var span := tan(deg_to_rad(camera.fov*.5))
	var wide := span*maxf(aspect,1.)
	var tall := span/minf(aspect,1.)
	var across := Vector3.UP.cross(lens).normalized()
	var up := lens.cross(across).normalized()
	var distance := .97
	for p: Vector3 in [adult+Vector3.UP*.125,child+Vector3.UP*.132,thumb,crow.position-Vector3.UP*.08]:
		var rel := p-focus
		var margin := .115
		distance=maxf(distance,rel.dot(lens)+maxf((absf(rel.dot(across))+margin)/wide,(absf(rel.dot(up))+margin)/tall))
	camera.look_at_from_position(setting.to_global(focus+lens*distance),setting.to_global(focus),Vector3.UP)

static func greet(setting: Node3D, screen: SubViewport, reduced: bool, manual: bool = false) -> void:
	var mother := setting.get_node("Sella") as MeshInstance3D
	var boy := setting.get_node("Oren") as MeshInstance3D
	var gaze := _fit_gaze(boy)
	var face := boy.mesh as ArrayMesh
	var grease_index := face.surface_find_by_name("ChinGrease")
	var grease: StandardMaterial3D
	var grease_alpha := 1.0
	if grease_index>=0:
		grease=face.surface_get_material(grease_index).duplicate() as StandardMaterial3D
		if grease!=null:
			grease_alpha=grease.albedo_color.a
			grease.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			boy.set_surface_override_material(grease_index,grease)
	var show_wipe := func(t: float) -> void:
		if gaze != null:
			# His already-raised face stays in place for the thumb on his chin.
			# Follow the high empty porch, address the keeper, then catch his
			# mother's reaching hand in his near field of view.
			var bell := 1.0-smoothstep(.13,.24,t)
			var hand := smoothstep(.39,.50,t) * (1.0-smoothstep(.83,.96,t))
			var lower_lids := 0.0 if reduced else smoothstep(.51,.55,t)*(1.0-smoothstep(.565,.63,t))
			gaze.set_blend_shape_value(0,bell)
			gaze.set_blend_shape_value(1,hand)
			gaze.set_blend_shape_value(2,lower_lids)
		var reach := smoothstep(.08,.45,t)
		var wipe := smoothstep(.52,.73,t)
		var back := smoothstep(.84,1.,t)
		mother.set_blend_shape_value(0,reach*(1.-wipe))
		mother.set_blend_shape_value(1,wipe*(1.-back))
		if grease!=null:
			var color := grease.albedo_color
			color.a=grease_alpha*(1.-smoothstep(.51,.73,t))
			grease.albedo_color=color
		screen.render_target_update_mode=SubViewport.UPDATE_ONCE
	var keeper := basin(setting)
	var family := func() -> void:
		var held := keeper.still if keeper != null else reduced
		if held:
			show_wipe.call(.72)
		else:
			var motion := setting.create_tween()
			motion.tween_method(show_wipe,0.,1.,2.5)
	if keeper == null:
		family.call()
	else:
		show_wipe.call(0.)
		keeper.begin(screen,reduced,manual,frame.bind(setting),family)


static func _fit_gaze(boy: MeshInstance3D) -> MeshInstance3D:
	var moving := boy.get_node_or_null("PorchGaze") as MeshInstance3D
	var figure := boy.mesh as ArrayMesh
	if moving == null or moving.mesh == null or figure == null:
		return null
	if moving.visible:
		return moving
	var slots := PackedInt32Array()
	for name_key: StringName in [&"WarmEyes", &"Brows", &"OrenSkin"]:
		var index := figure.surface_find_by_name(name_key)
		if index < 0 or boy.get_active_material(index) == null:
			return null
		slots.append(index)
	# The small fitted lids use Oren's own facial UVs. The existing skin,
	# including his cheek and the point Sella touches, stays on the figure.
	for i in slots.size():
		moving.set_surface_override_material(i,boy.get_active_material(slots[i]))
	var hidden := StandardMaterial3D.new()
	hidden.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hidden.albedo_color = Color(0,0,0,0)
	hidden.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	boy.set_surface_override_material(slots[0],hidden)
	boy.set_surface_override_material(slots[1],hidden)
	moving.visible = true
	return moving
