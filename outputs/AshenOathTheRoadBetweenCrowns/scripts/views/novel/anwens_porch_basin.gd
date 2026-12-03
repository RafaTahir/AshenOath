extends Node3D
## Anwen's thumb braces the flared lip as the opposite side clips the real
## oak upright. The threshold's material slots lend this insert its one pot.

const BASE := Vector3(-.69,.003,-.077)
const POST_FACE := Vector3(-.716,.948,-.281)
const OUTER_RIM := Vector3(0,.1588,-.198)
const TIP_AXIS := Vector3(-.84,0,-.54)
const FOCUS := Vector3(-.647,.928,-.102)
const LENS := Vector3(-.34,.41,1.)
const TO_DETAIL := "Look at Anwen’s basin"
const BACK := "Back to Oren and Sella"

var ready_to_show := false
var in_detail := false
var requested := false
var still := false
var screen: SubViewport
var camera: Camera3D
var threshold: MeshInstance3D
var vessel: Node3D
var spill: Node3D
var water := ImmediateMesh.new()
var pouring := ImmediateMesh.new()
var pour_finish: StandardMaterial3D
var drops: Array[MeshInstance3D] = []
var metal_slot := -1
var water_slot := -1
var original_metal: Material
var original_water: Material
var wet: StandardMaterial3D
var hidden_finish: StandardMaterial3D
var tempo: Tween
var after: Callable
var reframe_family: Callable

func prepare() -> bool:
	if ready_to_show: return true
	threshold = get_node_or_null("../Threshold") as MeshInstance3D
	camera = get_node_or_null("../Shot") as Camera3D
	var grip := get_node_or_null("Vessel/Hand") as MeshInstance3D
	var palette := get_meta("hand_palette",null) as ArrayMesh
	if threshold == null or camera == null or grip == null or grip.mesh == null or palette == null: return false
	var setting := threshold.mesh as ArrayMesh
	var skin := palette.surface_find_by_name("Anwen Hand")
	if setting == null or skin < 0: return false
	metal_slot = setting.surface_find_by_name("Handworked basin")
	water_slot = setting.surface_find_by_name("Water on stone and in the basin")
	if metal_slot < 0 or water_slot < 0: return false
	grip.material_override = palette.surface_get_material(skin)
	vessel = grip.get_parent() as Node3D
	original_metal = threshold.get_surface_override_material(metal_slot)
	original_water = threshold.get_surface_override_material(water_slot)
	wet = threshold.get_active_material(water_slot) as StandardMaterial3D
	if wet == null or grip.material_override == null: return false
	hidden_finish = StandardMaterial3D.new()
	hidden_finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hidden_finish.albedo_color.a = 0.
	hidden_finish.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var iron := ArrayMesh.new()
	iron.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,setting.surface_get_arrays(metal_slot))
	iron.surface_set_material(0,threshold.get_active_material(metal_slot))
	var pot := MeshInstance3D.new()
	pot.name = "ShrinePorchBasin"
	pot.mesh = iron
	pot.position = -BASE
	vessel.add_child(pot)
	var surface := MeshInstance3D.new()
	surface.name = "Waterline"
	surface.mesh = water
	add_child(surface)
	spill = Node3D.new()
	spill.name = "SpilledWater"
	add_child(spill)
	var drop_mesh := SphereMesh.new()
	drop_mesh.radius = 1.
	drop_mesh.height = 2.
	drop_mesh.radial_segments = 8
	drop_mesh.rings = 3
	var glint := StandardMaterial3D.new()
	glint.albedo_color = Color("#a0aaa2")
	glint.roughness = .15
	glint.metallic_specular = .58
	glint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glint.albedo_color.a = .70
	pour_finish = glint.duplicate() as StandardMaterial3D
	pour_finish.albedo_color = Color(.58,.65,.60,.49)
	pour_finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lip := MeshInstance3D.new()
	lip.name = "WaterOverTheLip"
	lip.mesh = pouring
	lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spill.add_child(lip)
	for i in 12:
		var drop := MeshInstance3D.new()
		drop.mesh = drop_mesh
		drop.material_override = glint
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spill.add_child(drop)
		drops.append(drop)
	ready_to_show = true
	return true


func begin(view: SubViewport, reduced: bool, manual: bool, family_frame: Callable, resume: Callable) -> void:
	screen = view
	still = reduced
	reframe_family = family_frame
	after = resume
	if not prepare() or reduced or manual:
		_resume_family()
		return
	# First the boy raises his painted crow, then comes the keeper's reaction.
	tempo = create_tween()
	tempo.tween_interval(.44)
	tempo.tween_callback(_enter)
	tempo.tween_method(_pose,0.,1.,1.50)
	tempo.tween_callback(_leave)


func action_label() -> String:
	return BACK if requested else TO_DETAIL


func toggle() -> void:
	if not ready_to_show: return
	if tempo != null:
		tempo.kill()
		tempo = null
	if requested:
		requested = false
		_leave()
		return
	requested = true
	if not in_detail: _enter()
	if still:
		_pose(.47)
	else:
		# The requested look holds the steadying hand until the reader leaves.
		tempo = create_tween()
		tempo.tween_method(_pose,0.,1.,1.50)


func prefer_still(value: bool, manual: bool) -> void:
	if not ready_to_show: return
	var changed := value and not still
	still = value
	if requested:
		if changed:
			if tempo != null: tempo.kill()
			_pose(.47)
	elif (value or manual) and tempo != null and tempo.is_running():
		tempo.kill()
		tempo = null
		_leave()


func frame() -> void:
	if not in_detail: return
	var size := camera.get_viewport().get_visible_rect().size
	if size.x <= 0. or size.y <= 0.: return
	# A palm-width of room beyond the rim keeps the open sleeve out of the
	# frame. In landscape the post meets the lip near the upper left.
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 36.
	var distance := .76*clampf(size.x/size.y/1.85,1.,1.22)
	camera.look_at_from_position(to_global(FOCUS+LENS.normalized()*distance),to_global(FOCUS),Vector3.UP)


func _enter() -> void:
	in_detail = true
	threshold.set_surface_override_material(metal_slot,hidden_finish)
	threshold.set_surface_override_material(water_slot,hidden_finish)
	show()
	frame()
	_pose(0.)


func _leave() -> void:
	if in_detail:
		in_detail = false
		hide()
		threshold.set_surface_override_material(metal_slot,original_metal)
		threshold.set_surface_override_material(water_slot,original_water)
	if reframe_family.is_valid(): reframe_family.call()
	_resume_family()
	screen.render_target_update_mode = SubViewport.UPDATE_ONCE


func _resume_family() -> void:
	if not after.is_valid(): return
	var resume := after
	after = Callable()
	resume.call()


func _bowl_transform(t: float) -> Transform3D:
	var strike := smoothstep(.035,.295,t)
	var tip := smoothstep(.26,.445,t)*(1.-smoothstep(.50,.94,t))
	var recoil := smoothstep(.30,.38,t)*(1.-smoothstep(.39,.67,t))
	var lower := smoothstep(.72,1.,t)
	var basis := Basis(TIP_AXIS.normalized(),.021+.255*tip)
	var contact := POST_FACE+Vector3(.007*recoil,-.082*lower,.073*(1.-strike)+.015*recoil+.022*lower)
	return Transform3D(basis,contact-basis*OUTER_RIM)


func _pose(t: float) -> void:
	var pose := _bowl_transform(t)
	vessel.transform = pose
	_fill(pose,t)
	_pour(t)
	for i in drops.size():
		var launch := .32+.016*(i%5)+.044*(i/5)
		var elapsed := (t-launch)*1.50
		var drop := drops[i]
		drop.visible = elapsed>=0. and elapsed<.48
		if not drop.visible: continue
		var angle := -1.215+.055*(i%7)
		var edge := _bowl_transform(launch)*_rim(angle,.208,.157)
		var velocity := Vector3(cos(angle)*(.15+.022*(i%3)),.025+.024*(i%4),sin(angle)*.115)
		var fall := Vector3.DOWN*9.8
		drop.position = edge+velocity*elapsed+fall*.5*elapsed*elapsed
		var radius := .0019+.00075*(i%4)
		var direction := (velocity+fall*elapsed).normalized()
		var across := direction.cross(Vector3.RIGHT).normalized()
		drop.basis = Basis(across,direction,across.cross(direction)).scaled_local(Vector3(radius,radius*(1.4+2.9*elapsed),radius))
	screen.render_target_update_mode = SubViewport.UPDATE_ONCE


func _pour(t: float) -> void:
	pouring.clear_surfaces()
	if t <= .32 or t >= .7296: return
	# Thin broad sheet at the lowest side; the last two scallops detach at
	# slightly different times. Every row remembers where its lip was at birth.
	pouring.surface_begin(Mesh.PRIMITIVE_TRIANGLES,pour_finish)
	for strand in 2:
		var start := .32+.025*strand
		var end := .56+.013*strand
		var first_age := maxf(0.,(t-end)*1.50)
		var last_age := minf(.235,(t-start)*1.50)
		if first_age >= last_age: continue
		var previous := PackedVector3Array()
		for j in 7:
			var age := lerpf(first_age,last_age,float(j)/6.)
			var born := t-age/1.50
			var width := .052*smoothstep(start,start+.023,born)*(1.-smoothstep(end-.036,end,born))
			width *= lerpf(1.,.38,age/.235)
			var aim := -.999+.107*strand+.018*sin(age*17.+strand)
			var row := PackedVector3Array()
			for side: float in [-1.,1.]:
				var a := aim+side*width
				var point := _bowl_transform(born)*_rim(a,.208,.157)
				var v := Vector3(cos(a)*.19,.009,sin(a)*.17)
				row.append(point+v*age+Vector3.DOWN*(4.9*age*age))
			if not previous.is_empty():
				var normal := (row[0]-previous[0]).cross(previous[1]-previous[0]).normalized()
				pouring.surface_set_normal(normal)
				for vertex: Vector3 in [previous[0],previous[1],row[1],previous[0],row[1],row[0]]:
					pouring.surface_add_vertex(vertex)
			previous = row
	pouring.surface_end()


func _rim(a: float,r: float,h: float) -> Vector3:
	var hand := 1.+.0051*sin(a*5.+.5)+.0031*sin(a*9.-1.13)
	return Vector3(r*1.04*hand*cos(a),h+.0018*sin(a*3.+.42),r*.95*hand*sin(a))


func _fill(pose: Transform3D,t: float) -> void:
	# The free surface stays level. Intersect it with the frustum of the bowl
	# on each radial so its wet edge stays against the moving metal.
	var rise := clampf(.149-.025*smoothstep(.32,.66,t),.12,.149)
	var top := pose.origin.y+rise
	for i in 40:
		top = minf(top,(pose*_rim(TAU*i/40.,.197,.154)).y)
	var points := PackedVector3Array()
	for i in 40:
		var a := TAU*i/40.
		var lo := pose*_rim(a,.138,.055)
		var mid := pose*_rim(a,.177,.110)
		var hi := pose*_rim(a,.197,.154)
		var p := lo.lerp(mid,clampf(inverse_lerp(lo.y,mid.y,top),0.,1.)) if top < mid.y else mid.lerp(hi,clampf(inverse_lerp(mid.y,hi.y,top),0.,1.))
		points.append(p)
	var center := Vector3(pose.origin.x,top,pose.origin.z)
	water.clear_surfaces()
	water.surface_begin(Mesh.PRIMITIVE_TRIANGLES,wet)
	water.surface_set_normal(Vector3.UP)
	water.surface_set_color(Color("#777f71"))
	for i in points.size():
		water.surface_add_vertex(center)
		water.surface_add_vertex(points[i])
		water.surface_add_vertex(points[(i+1)%points.size()])
	water.surface_end()
