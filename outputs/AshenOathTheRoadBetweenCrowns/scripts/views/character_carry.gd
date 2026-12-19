extends RefCounted

## The same contact point must stay inside the palm when a retained meal
## or vessel changes orientation. Solve from the crust or rim to the wrists.
const Arm = preload("res://scripts/views/character_arm_ik.gd")
const Vessels = preload("res://scripts/held_prop_geometry.gd")
static var _finishes: Dictionary = {}

const STAFF_PORTION := Vector3(.166,.043,.142)
const FAMILY_LOAF := Vector3(.2,.047,.32)

# The left hand works alone if the staff owns the right. Fit the contact
# to a real vertex on the lower crust, then solve the arm to the palm pad.
static func _crust(single:bool) -> Vector3:
	var band := (2. if single else 4.)*PI/13.
	return Vector3(0., -cos(band), sin(band)) * (STAFF_PORTION if single else FAMILY_LOAF) * .5

static func _pad(arm:Dictionary, single:bool=false) -> Vector3:
	var center:Vector3 = arm.palm
	return center + (arm.frame as Basis).z * float(arm.side) * center.length() * (.202 if single else .21)

static func bread_grip(rig: Skeleton3D, measurement: Dictionary) -> Dictionary:
	var single := str(measurement.bone)=="hand_l"
	var arm := Arm.bind_gripping_hand(rig,"l" if single else "r",-1. if single else 1.)
	if arm.is_empty():return {}
	var fit := measurement.duplicate(true)
	fit["palm"] = _pad(arm, single)
	fit["anchor"] = _crust(single)
	return fit

static func flatbread(single:bool=false) -> ArrayMesh:
	var size:= STAFF_PORTION if single else FAMILY_LOAF
	var loaf := SphereMesh.new()
	loaf.radius = 0.5
	loaf.height = 1.0
	loaf.radial_segments = 32
	loaf.rings = 12
	var arrays := loaf.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for index in vertices.size():
		vertices[index] *= size
		normals[index] = (normals[index] / size).normalized()
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	var flatbread := ArrayMesh.new()
	flatbread.resource_name = "StaffPortion" if single else "FamilyLoaf"
	flatbread.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return flatbread

## The contact surface stays identical to its calibrated source. Only
## vertex color changes. The two iron hoops follow the vessel as children.
static func finish(socket: Node3D, style: String) -> void:
	if style not in ["bread", "supply"] or not socket or socket.get_child_count() == 0: return
	var grip := socket.get_child(0)
	if grip.get_child_count() == 0: return
	var item := grip.get_child(0) as MeshInstance3D
	if not item or not item.mesh: return
	var key := "staff_portion" if style=="bread" and item.mesh.resource_name=="StaffPortion" else style
	if not _finishes.has(key) or not is_instance_valid(_finishes[key].get_ref()):
		var arrays := item.mesh.surface_get_arrays(0)
		var colors := PackedColorArray()
		for p: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			if style == "bread":
				var toast := clampf(0.66 - 12.0 * p.y + 0.26 * sin(118.0 * p.z + sin(85.0 * p.x)) * cos(143.0 * p.x), 0.0, 1.0)
				colors.append(Color("ca8e4c").lerp(Color("653416"), toast))
			else:
				var a := atan2(p.z,p.x)
				var grain := 0.32 * sin(a*22.0 + p.y*8.0) + 0.15 * cos(a*7.0)
				var outside := Vector2(p.x,p.z).length() > 0.053
				colors.append(Color("aa703c").lerp(Color("4d3021"), 0.51 + grain if outside else 0.93))
		arrays[Mesh.ARRAY_COLOR] = colors
		var colored := ArrayMesh.new()
		colored.resource_name = item.mesh.resource_name
		colored.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.92 if style=="bread" else 0.76
		colored.surface_set_material(0, material)
		_finishes[key] = weakref(colored)
		item.mesh = colored
	else:
		item.mesh = _finishes[key].get_ref()
	item.material_override = null
	if style == "supply":
		for band: Vector2 in [Vector2(-0.082,0.108),Vector2(0.083,0.066)]:
			var hoop := MeshInstance3D.new()
			hoop.name = "FootBand" if band.x<0.0 else "LipBand"
			hoop.mesh = Vessels.vessel(band.y-0.0016,band.y+0.0016,0.012,0.002,16)
			var iron := StandardMaterial3D.new()
			iron.albedo_color = Color("483b34")
			iron.roughness = 0.69
			iron.metallic = 0.46
			hoop.material_override = iron
			hoop.position.y = band.x
			item.add_child(hoop)

static func place(modifier: Node, rig: Skeleton3D, scoped: Dictionary, forward: Vector3) -> bool:
	var socket := modifier.tool as BoneAttachment3D
	if not is_instance_valid(socket) or socket.get_child_count() != 1:
		return false
	var grip := socket.get_child(0) as Node3D
	if not grip or grip.get_child_count() < 1: return false
	var item := grip.get_child(0) as MeshInstance3D
	if not item: return false
	var data: Dictionary = scoped.get("record", {})
	var arms: Dictionary = modifier.carry_arms
	var key := "l" if socket.bone_name == &"hand_l" else "r"
	if not arms.has(key): return false
	var own: Dictionary = arms[key]
	var holder := float(own.side)
	var across := forward.cross(Vector3.UP).normalized()
	var outside := across * holder
	var meal: bool = modifier.tool_kind == "bread"
	var anchor: Vector3 = _crust(key=="l") if meal else data.get("anchor", Vector3(0,-0.115,0.11))
	var contact_point: Vector3 = _pad(own, key=="l") if meal else data.get("palm", own.palm)
	var scale := rig.global_basis.y.length()
	var base := Arm.world(rig, int(modifier.spine))
	var tip := 0.0
	var two_hands: bool = not modifier.anwen_staff_pose
	var bias: Vector2 = scoped.get("goal",Vector2.ZERO)
	var height := -0.205
	var depth := 0.334
	if meal:
		# A lift, a brief pause and a slower release. Each actor starts at a
		# different point in the natural eating rhythm.
		var t := fposmod(float(modifier.elapsed), 5.8)
		tip = smoothstep(1.45, 2.55, t) * (1.0 - smoothstep(2.94, 4.34, t))
		height = lerpf(-0.165, 0.187, tip)
		depth = lerpf(0.342, 0.249, tip)
	if meal and modifier.activity == "seated_eat":
		height += maxf(0., float(modifier.lap_height)-.066) * (1.0-tip)
	var center := base + Vector3.UP * (height * scale) + forward * (depth * scale + 0.4 * bias.x)
	center += outside * (0.052 if not two_hands else 0.0) + across * bias.y * 0.32
	var near_edge := Vector3(anchor.x, 0.0, anchor.z).normalized()
	var axis := outside.rotated(Vector3.UP, holder * 0.13)
	var tilt := -0.037 - 0.19 * tip if meal else 0.0
	var orient := Basis(across, tilt) * Basis(Quaternion(near_edge, axis))
	if near_edge.dot(axis) < -0.99:
		orient = Basis(across, tilt) * Basis(Vector3.UP, near_edge.signed_angle_to(axis, Vector3.UP))
	var point := center + orient * anchor
	var reached := _palm(rig, own, point, contact_point, across, forward, modifier.pose_weight, meal, orient.y, not two_hands)
	if not reached.is_finite(): return false
	# Express the actual grip in the live hand frame. BoneAttachment has
	# not yet published, and its previous global transform is stale.
	var hand := rig.global_transform * rig.get_bone_global_pose(socket.bone_idx)
	var palm: Vector3 = hand * contact_point
	var active := Transform3D(orient, palm - orient * anchor)
	item.transform = (hand * grip.transform).affine_inverse() * active
	var other := "r" if key == "l" else "l"
	if two_hands and arms.has(other):
		var support: Dictionary = arms[other]
		var contact := anchor * (Vector3(1.,1.,-1.) if meal else Vector3(-.82,1.,-.82))
		var second_pad:Vector3 = _pad(support) if meal else support.palm
		_palm(rig, support, active * contact, second_pad, across, forward, modifier.pose_weight, meal, orient.y)
	socket.visible = bool(scoped.get("visible",true)) and modifier.pose_weight >= 0.99
	return true

static func _palm(rig: Skeleton3D, arm: Dictionary, target: Vector3, landmark: Vector3,
		right: Vector3, forward: Vector3, weight: float, meal: bool, up: Vector3, single: bool = false) -> Vector3:
	var side := float(arm.side)
	var inward := -right * side
	var pad := (up + inward * .15).normalized() if meal else (Vector3.UP + inward * 1.25).normalized()
	var fingers := (forward + inward * (.77 if meal else .44)).slide(pad).normalized()
	var z := pad * side
	var wrist := (Basis(fingers.cross(z), fingers, z) * (arm.frame as Basis).inverse()).orthonormalized()
	var scale := (rig.global_basis * rig.get_bone_global_pose(arm.hand).basis).get_scale().abs()
	var goal := target - wrist * (scale * landmark)
	var pole := right * side * 0.38 - Vector3.UP * 0.94
	var reached := Arm.solve(rig, arm, Arm.world(rig, int(arm.hand)).lerp(goal, weight), right, wrist, pole, weight)
	if reached.is_finite():
		var thumb := target + fingers * .026 + pad * .016
		if meal:
			thumb = target - inward * (.067 if single else .055) + pad * .027 + forward * .008
		Arm.close_gripping_fingers(rig, arm, thumb, (.067 if meal else .40) * weight)
	return reached

static func score(bread: MeshInstance3D, single:bool=false) -> void:
	var scores := MeshInstance3D.new()
	scores.name = "ScoredFlatbreadCrust"
	scores.mesh = Vessels.bread_scores()
	scores.scale = (STAFF_PORTION if single else FAMILY_LOAF)/Vector3(.20,.025,.32)
	scores.material_override = StandardMaterial3D.new()
	scores.material_override.albedo_color = Color("d89a57")
	scores.material_override.roughness = .94
	bread.add_child(scores)
