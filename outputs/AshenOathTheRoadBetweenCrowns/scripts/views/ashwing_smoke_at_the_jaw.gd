extends Node3D

## Chapter 13's first seep issues between the jaw plates, while most of the
## breath is still in the throat. Each upper lip has its own M07 skin weights.
const SMOKE := preload("res://shaders/ashwing_jaw_smoke.gdshader")
const LIPS := [Vector3(-.12178,3.76163,1.19410),Vector3(.13561,3.76551,1.18493)]
const JAWS := [Vector3(-.145714,3.718386,1.204070),Vector3(.145665,3.718298,1.203128)]
const INFLUENCES := [Vector3(.69805,.30030,.00165),Vector3(.72093,.27579,.00328)]

var _rig: Skeleton3D
var _bones := PackedInt32Array()
var _bind_poses: Array[Transform3D] = []
var _ribbons: Array[MeshInstance3D] = []
var _ink := ShaderMaterial.new()

static func attach(pouch: MeshInstance3D):
	var rig := pouch.get_node_or_null(pouch.skeleton) as Skeleton3D
	if rig == null or pouch.skin == null: return null
	var smoke := new()
	smoke._rig = rig
	for bone_name: StringName in [&"Head",&"Jaw",&"Neck"]:
		var bone := rig.find_bone(bone_name)
		var slot := -1
		for i in pouch.skin.get_bind_count():
			var named := pouch.skin.get_bind_name(i)
			if named == bone_name or (named == &"" and pouch.skin.get_bind_bone(i) == bone):
				slot = i
				break
		if bone < 0 or slot < 0:
			smoke.free()
			return null
		smoke._bones.append(bone)
		smoke._bind_poses.append(pouch.skin.get_bind_pose(slot))
	smoke.name = &"SmokeBetweenTheJawPlates"
	smoke._ink.shader = SMOKE
	smoke.visible = false
	pouch.add_child(smoke)
	for side: float in [-1.,1.]:
		var ribbon := MeshInstance3D.new()
		ribbon.mesh = _ribbon(side)
		ribbon.material_override = smoke._ink
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ribbon.layers = pouch.layers
		smoke.add_child(ribbon)
		smoke._ribbons.append(ribbon)
	return smoke

static func _ribbon(side: float) -> ArrayMesh:
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS := 12
	for plane in 2:
		var first := plane*(STEPS+1)*2
		for i in range(STEPS+1):
			var t := float(i)/STEPS
			var flank := .010+.245*t
			var lift := .006+.22*t*t+.023*sin(t*TAU)
			var aft := -.095*t+.028*sin(PI*t)*(1. if side>0. else -.7)
			var width := .012+.051*t
			var cross_axis := Vector3(-side*.44,.90,0.) if plane==0 else Vector3(0.,.13,.99)
			for edge in 2:
				strip.set_uv(Vector2(float(edge),t))
				strip.set_uv2(Vector2(.22 if side<0. else .74,float(plane)))
				strip.add_vertex(Vector3(side*flank,lift,aft)+cross_axis*width*(edge*2.-1.))
			if i == 0: continue
			var j := first+2*i
			for index: int in [j-2,j-1,j,j,j-1,j+1]: strip.add_index(index)
	return strip.commit()

func draw_breath(fill: float, phase: float) -> void:
	var head := _rig.get_bone_global_pose(_bones[0])*_bind_poses[0]
	var jaw := _rig.get_bone_global_pose(_bones[1])*_bind_poses[1]
	var neck := _rig.get_bone_global_pose(_bones[2])*_bind_poses[2]
	for i in 2:
		var lip: Vector3 = LIPS[i]
		var w: Vector3 = INFLUENCES[i]
		var upper := (head*lip)*w.x+(jaw*lip)*w.y+(neck*lip)*w.z
		var lower: Vector3 = jaw*JAWS[i]
		_ribbons[i].global_transform = _rig.global_transform*Transform3D(head.basis,upper.lerp(lower,.55))
	_ink.set_shader_parameter(&"charge",fill)
	_ink.set_shader_parameter(&"drift",phase)
	visible = true
