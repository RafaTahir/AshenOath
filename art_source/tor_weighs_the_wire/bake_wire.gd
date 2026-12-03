extends SceneTree

const ORIGINAL := "res://assets/narrative_props/crow/TwoWireTurns.res"
const OUT := "res://assets/characters/tor_binding_wire.res"
const SAMPLES := 55
const FREE_LENGTH := .0456
const PULL := &"SecondTurnBites"
var output := ArrayMesh.new()
var pivot := Vector3.ZERO

func _initialize() -> void:
	var native := load(ORIGINAL) as ArrayMesh
	if native == null: quit(1); return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	pivot = _original_line(9.0/39.0)
	output.resource_name = "Tor’s recovered binding wire"
	output.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	output.add_blend_shape(PULL)
	var stock := native.surface_get_material(0)
	var shell := native.surface_get_arrays(0)
	var points: PackedVector3Array = shell[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = shell[Mesh.ARRAY_NORMAL]
	var bite := PackedVector3Array()
	var quiescent := PackedVector3Array()
	for i in points.size():
		var best := INF
		var nearest := 0
		for k in 40:
			var d := points[i].distance_squared_to(_original_line(k/39.0))
			if d < best: best = d; nearest = k
		points[i] -= pivot
		bite.append(_bite(nearest/39.0))
		quiescent.append(Vector3.ZERO)
	shell[Mesh.ARRAY_VERTEX] = points
	var movement := []
	movement.resize(Mesh.ARRAY_MAX)
	movement[Mesh.ARRAY_VERTEX] = bite
	movement[Mesh.ARRAY_NORMAL] = quiescent
	if shell[Mesh.ARRAY_TANGENT] != null:
		var tangent_delta := PackedFloat32Array()
		tangent_delta.resize(points.size()*4)
		movement[Mesh.ARRAY_TANGENT] = tangent_delta
	output.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shell, [movement])
	output.surface_set_material(0,stock)
	output.surface_set_name(0,"TheOriginalTwoTurns")
	var loose := _tail(false)
	var taut := _tail(true)
	_add_tail(loose,taut,stock)
	output.set_meta("first_turn",Vector3.ZERO)
	output.set_meta("second_turn",_original_line(28./39.)-pivot)
	output.set_meta("second_motion",_bite(28./39.))
	output.set_meta("free_start",loose[SAMPLES-2])
	output.set_meta("free_taut",taut[SAMPLES-2])
	output.set_meta("tip_start",loose[-1])
	output.set_meta("tip_taut",taut[-1])
	output.set_meta("tor_pads",data)
	var result := ResourceSaver.save(output,OUT,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result != OK: push_error(error_string(result))
	else: print("Tor first turn ",Vector3.ZERO, " second ",output.get_meta("second_turn")," free ",loose[SAMPLES-2]," -> ",taut[SAMPLES-2])
	quit(result)

func _original_line(t: float) -> Vector3:
	# The dimensions and phase are the original crow maker's wire centerline,
	# expressed here in metres so a finger can seat on a specific saved turn.
	var a := TAU*2.02*t-.42
	return Vector3(-.48+4.08*cos(a),40.65+3.95*t+.31*cos(a+.17),.18+2.71*sin(a))*.001

func _bite(t: float) -> Vector3:
	var a := TAU*2.02*t-.42
	var pressure := smoothstep(.46,.68,t)
	return Vector3(-.00032*cos(a),-.00045,-.00022*sin(a))*pressure

func _tail(taut: bool) -> PackedVector3Array:
	var start := _original_line(1.)-pivot
	if taut: start+=_bite(1.)
	var path := PackedVector3Array([start])
	for i in SAMPLES:
		var u := (i+.5)/float(SAMPLES)
		var curl := (1.-smoothstep(0.,.18,u))*.36
		var loop := sin(TAU*u)*pow(maxf(0.,sin(PI*u)),.6)
		var yaw := curl+loop*(.12 if taut else 1.46)
		var pitch := (1.-smoothstep(0.,.15,u))*.09 + loop*(.035 if taut else -.26)
		var tangent := Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
		path.append(path[-1] + tangent*(FREE_LENGTH/float(SAMPLES)))
	return path

func _add_tail(rest: PackedVector3Array, pulled: PackedVector3Array, material: Material) -> void:
	var poses: Array[PackedVector3Array] = []
	var shading: Array[PackedVector3Array] = []
	var indices := PackedInt32Array()
	for path: PackedVector3Array in [rest,pulled]:
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		for i in path.size():
			var tangent := (path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
			var face := Vector3.UP.slide(tangent).normalized()
			var side := face.cross(tangent).normalized()
			var twist := .51*(1.0-smoothstep(0.,.38,i/float(SAMPLES)))
			var frame := Basis(tangent,twist)
			for j in 8:
				var a := TAU*j/8.
				var offset := frame*(side*cos(a)*.00048+face*sin(a)*.00023)
				vertices.append(path[i]+offset)
				normals.append((frame*(side*cos(a)/.00048+face*sin(a)/.00023)).normalized())
				if i<SAMPLES and poses.is_empty():
					var p := i*8+j
					var n := i*8+((j+1)%8)
					indices.append_array(PackedInt32Array([p,p+8,n+8,p,n+8,n]))
		poses.append(vertices);shading.append(normals)
	for j in range(1,7):
		indices.append_array(PackedInt32Array([SAMPLES*8,SAMPLES*8+j+1,SAMPLES*8+j]))
	var arrays := []
	var delta := []
	arrays.resize(Mesh.ARRAY_MAX);delta.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=poses[0];arrays[Mesh.ARRAY_NORMAL]=shading[0];arrays[Mesh.ARRAY_INDEX]=indices
	var motion: PackedVector3Array=poses[1]
	var normals: PackedVector3Array=shading[1]
	for i in motion.size():
		motion[i]-=poses[0][i]
		normals[i]-=shading[0][i]
	delta[Mesh.ARRAY_VERTEX]=motion;delta[Mesh.ARRAY_NORMAL]=normals
	output.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[delta])
	output.surface_set_material(1,material)
	output.surface_set_name(1,"FlattenedFreeEnd")
