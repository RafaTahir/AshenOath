extends SceneTree
## The Old Mill's feeder and its deposits share a scene so the animal pack
## carries only this small piece of bank. The base creature stays independent.
const OUT := "res://assets/characters/silt_maw/sluice_sortings.scn"
const ACTOR := "silt_maw|res://assets_external/design_pack_v1/creatures/M09_Silt_Maw.glb"
const COLORS := [Color("#706e56"), Color("#84745c"), Color("#545b50")]
const STONE_SIZES := [Vector3(.031,.018,.023), Vector3(.024,.016,.029), Vector3(.020,.012,.035)]
var rng := RandomNumberGenerator.new()
var face_points := PackedVector3Array()
var face_normals := PackedVector3Array()
var face_bones := PackedInt32Array()
var face_weights := PackedFloat32Array()
var triangles := PackedInt32Array()
var jaw_slot := -1
var head_slot := -1
var samples := 0
var anchors: Array[Vector3] = []
var stride := 4
const HEIGHT_ORIGIN := Vector2(-.24, -.28)
const HEIGHT_STEP := .012
const HEIGHT_SIZE := Vector2i(61, 47)
var heights := PackedByteArray()
var bank_building := false

func _initialize() -> void:
	call_deferred("_bake")

func _bake() -> void:
	rng.seed = 91047
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var original := (load(actors[ACTOR].path) as PackedScene).instantiate()
	var native := original.find_child("M09_RuntimeAssembly",true,false) as MeshInstance3D
	var rig := native.get_node_or_null(native.skeleton) as Skeleton3D
	var skin := native.skin
	var arrays := native.mesh.surface_get_arrays(0)
	face_points = arrays[Mesh.ARRAY_VERTEX]
	face_normals = arrays[Mesh.ARRAY_NORMAL]
	face_bones = arrays[Mesh.ARRAY_BONES]
	face_weights = arrays[Mesh.ARRAY_WEIGHTS]
	stride = int(face_bones.size()/face_points.size())
	for bind in skin.get_bind_count():
		var name := skin.get_bind_name(bind)
		if name == &"": name = rig.get_bone_name(skin.get_bind_bone(bind))
		if name == &"Jaw": jaw_slot = bind
		if name == &"Head": head_slot = bind
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0,index.size(),3):
		var mid := (face_points[index[i]] + face_points[index[i+1]] + face_points[index[i+2]]) / 3.
		if mid.z > 1.13 and mid.y < .27: triangles.append_array(index.slice(i,i+3))
	var scene := Node3D.new()
	scene.name = "SluiceSortings"
	var mud := SurfaceTool.new()
	mud.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1., 1.]:
		# Broken crescents under the outside of the two shovel plates, never
		# on the eyes, nostrils or teeth. Each vertex inherits the sampled skin.
		_ribbon(mud, side, 1.265, 1.555, .140, .017, 1.2)
		_ribbon(mud, side, 1.350, 1.602, .112, .012, 4.4)
		_ribbon(mud, side, 1.226, 1.338, .173, .008, 3.3)
		_ribbon(mud, side, 1.496, 1.585, .173, .006, 7.9)
	if jaw_slot < 0 or samples < 60:
		push_error("The retained M09 jaw surface is required to fit the deposits."); quit(1); return
	var fit := _commit(mud,"Wet silt caught in lower mouth folds",.48)
	_mesh(scene,"PlateSilt",fit)
	# Sample the native side of the shovel at each stone, preserving its
	# exact mixed-bone inverse bind rather than treating the jaw as rigid.
	var bindset := []
	for yz: Vector2 in [Vector2(.082,1.495),Vector2(.080,1.442),Vector2(.083,1.537)]:
		var p := _skin_at(1., yz.x, yz.y)
		if p.is_empty(): push_error("M09 gravel contact missing."); quit(1); return
		var slots: Dictionary = p.weights
		var bind := {}
		for k: int in slots:
			var name := skin.get_bind_name(k)
			if name == &"": name = rig.get_bone_name(skin.get_bind_bone(k))
			bind[name] = {"point":skin.get_bind_pose(k)*Vector3(p.point), "weight":slots[k]}
		bindset.append(bind)
		anchors.append(p.point)
	scene.set_meta("contacts",bindset)
	scene.set_meta("axis_origin",anchors[0])
	var bed := SurfaceTool.new()
	bed.begin(Mesh.PRIMITIVE_TRIANGLES)
	heights.resize(HEIGHT_SIZE.x*HEIGHT_SIZE.y)
	bank_building = true
	_bank(bed)
	bank_building = false
	scene.set_meta("bank_origin",HEIGHT_ORIGIN)
	scene.set_meta("bank_step",HEIGHT_STEP)
	scene.set_meta("bank_size",HEIGHT_SIZE)
	scene.set_meta("bank_heights_mm",heights)
	_mesh(scene,"SedimentFan",_commit(bed,"Wet grit, root fibres and shingle",.74))
	for i in STONE_SIZES.size():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var radii: Vector3 = STONE_SIZES[i]
		_stone(st,Vector3.ZERO,radii,COLORS[i],i+14)
		var rock := _mesh(scene,"NosedStone" + str(i+1),_commit(st,"Water-worn sluice stone",.51))
		rock.set_meta("radii",radii)
	var out := PackedScene.new()
	var err := out.pack(scene)
	if err == OK: err = ResourceSaver.save(out,OUT,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err == OK: print("Cooked ",OUT," (",FileAccess.get_size(OUT)," bytes). M09 shovel contacts: ",anchors,", fitted jaw triangles: ",samples)
	else: push_error(error_string(err))
	original.free()
	scene.free()
	quit(err)

func _skin_at(side: float,y: float,z: float) -> Dictionary:
	var best := -INF
	var hit := {}
	for j in range(0,triangles.size(),3):
		var a := triangles[j]
		var b := triangles[j+1]
		var c := triangles[j+2]
		var first := face_points[a]
		var au := face_points[b] - first
		var av := face_points[c] - first
		var denom := au.y*av.z-av.y*au.z
		if absf(denom) < .00000001: continue
		var u := ((y-first.y)*av.z-(z-first.z)*av.y) / denom
		var v := ((z-first.z)*au.y-(y-first.y)*au.z) / denom
		if u < -.00001 or v < -.00001 or u+v > 1.00001: continue
		var p := first + u*au + v*av
		if p.x*side <= best: continue
		var coeff := Vector3(1.-u-v,u,v)
		var weights := {}
		var normal := Vector3.ZERO
		for n in 3:
			var id := triangles[j+n]
			normal += face_normals[id]*coeff[n]
			for k in stride:
				var w := face_weights[id*stride+k]*coeff[n]
				if w < .00001: continue
				var bone := face_bones[id*stride+k]
				weights[bone] = float(weights.get(bone,0.)) + w
		best = p.x*side
		if float(weights.get(jaw_slot,0.)) + float(weights.get(head_slot,0.)) < .75: hit = {}; continue
		normal = normal.normalized()
		if normal.x*side < .05: normal = Vector3(side,.1,.1).normalized()
		hit = {"point":p,"normal":normal,"weights":weights}
	return hit

func _ribbon(st: SurfaceTool,side: float,z0: float,z1: float,y: float,width: float,seed_phase: float) -> void:
	var prev: Array[Dictionary] = []
	for i in 19:
		var t := i/18.
		var z := lerpf(z0,z1,t)
		var center := y + .006*sin(5.*t+seed_phase) + .007*(t-.5)
		var part: Array[Dictionary] = []
		var w := width*pow(maxf(.035,sin(PI*t)),.62)*(.87+.21*sin(17.*t+seed_phase))
		for j in 5:
			var s := j*.50-1.
			var local_y := center + s*w + .0017*sin(18.*t+2.3*j)
			var hit := _skin_at(side,local_y,z)
			if hit.is_empty(): break
			var ridge := .0012 + .0065*(1.-s*s)*sin(PI*t)
			hit.point = Vector3(hit.point) + Vector3(hit.normal)*ridge
			var shade := clampf(.14+.29*(1.+s)+.11*sin(13.*t+seed_phase)+.07*cos(7.*j+3.*t),0.,1.)
			hit.color = Color("#514a3e").lerp(Color("#92866a"),shade)
			part.append(hit)
		if part.size() == 5 and prev.size() == 5:
			for j in 4:
				var patch := [prev[j],prev[j+1],part[j+1],prev[j],part[j+1],part[j]]
				if side > 0.: patch.reverse()
				for row: Dictionary in patch:
					var ids := PackedInt32Array()
					var fractions := PackedFloat32Array()
					var sorted: Array = row.weights.keys()
					sorted.sort_custom(func(a:int,b:int)->bool: return row.weights[a]>row.weights[b])
					var sum := 0.
					for k in mini(4,sorted.size()):
						ids.append(sorted[k]); fractions.append(row.weights[sorted[k]]); sum += fractions[k]
					while ids.size()<4: ids.append(0); fractions.append(0.)
					for k in 4: fractions[k] /= sum
					st.set_bones(ids); st.set_weights(fractions); st.set_normal(row.normal)
					st.set_color(Color(row.color).srgb_to_linear()); st.add_vertex(row.point)
				samples += 2
		prev = part

func _mesh(scene: Node3D, label: String, mesh: ArrayMesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	scene.add_child(part)
	part.owner = scene
	return part

func _commit(st: SurfaceTool, label: String, roughness: float) -> ArrayMesh:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = roughness
	material.resource_name = label
	st.set_material(material)
	st.index()
	return st.commit()

func _bank(st: SurfaceTool) -> void:
	# The sandy wet seam breaks into islands. Ends of spent plant fibre
	# and fine shingle lie in the fan, with intact banks of earth between.
	# A packed lip just beneath the snout supports the stones from contact
	# through the first turn. The lower apron blends out into the sluice.
	var last := PackedVector3Array()
	for ix in 9:
		var x := lerpf(-.20,.29,ix/8.)
		var row := PackedVector3Array()
		for iz in 8:
			var z := lerpf(-.168,.169,iz/7.)
			var rim := smoothstep(-.20,-.10,x)*(1.-smoothstep(.045,.29,x))
			var bank := (1.-smoothstep(.072,.164,absf(z)))*rim
			var h := (.054+.004*sin(11.*z+2.*x)+.006*cos(16.*x-3.*z))*bank-.002
			row.append(Vector3(x,h,z))
		if ix>0:
			for j in range(7):
				var shade := Color("#655c48").lerp(Color("#82735a"),rng.randf_range(.15,.58))
				_triangle(st,last[j],last[j+1],row[j+1],shade)
				_triangle(st,last[j],row[j+1],row[j],shade)
		last = row
	for n in 13:
		var c := Vector3(rng.randf_range(-.063,.30),0.,rng.randf_range(-.116,.122))
		var extent := Vector3(rng.randf_range(.055,.13),rng.randf_range(.008,.022),rng.randf_range(.032,.071))
		_stone(st,c,extent,Color("#675d49").lerp(Color("#82745a"),rng.randf_range(.1,.8)),n+2)
	for n in 32:
		var c := Vector3(rng.randf_range(.04,.39),.005,rng.randf_range(-.15,.16))
		var size := rng.randf_range(.004,.014)
		_stone(st,c,Vector3(1.,.53,.71)*size,COLORS[n%3],31+n)
	for n in 12:
		var origin := Vector3(rng.randf_range(.09,.32),.016,rng.randf_range(-.12,.11))
		var curve := Vector3(rng.randf_range(.05,.11),0.,rng.randf_range(-.045,.071))
		var width := rng.randf_range(.0008,.0021)
		var previous := origin
		for j in range(1,6):
			var t := j/5.
			var here := origin+curve*t+Vector3(.004*sin(n+t*4.),.005*sin(PI*t),.008*sin(t*4.))
			var perpendicular := Vector3(-curve.z,0.,curve.x).normalized()*width
			var color := Color("#988665").darkened(.12*sin(t*2.))
			_triangle(st,previous-perpendicular,here+perpendicular,here-perpendicular,color)
			_triangle(st,previous-perpendicular,previous+perpendicular,here+perpendicular,color)
			previous = here

func _stone(st: SurfaceTool,c: Vector3,radii: Vector3,color: Color,seed_number: int) -> void:
	var rough := RandomNumberGenerator.new()
	rough.seed = seed_number*983+73
	var prev := PackedVector3Array()
	var twist := rough.randf_range(-.32,.32)
	var sides := 6 if radii.x<.017 else 9
	var rows := 3 if bank_building else 5
	for j in rows+1:
		var pitch := lerpf(-PI*.50,PI*.50,float(j)/rows)
		var ring := PackedVector3Array()
		for i in sides:
			var angle := (i+(j%2)*.29)*TAU/sides+twist
			var r := rough.randf_range(.86,1.12)
			var shape := Vector3(cos(pitch)*cos(angle)*r,sin(pitch)*(.90+.10*cos(angle)),cos(pitch)*sin(angle)*r)
			shape.x += .16*shape.z*shape.y
			ring.append(c+radii*shape)
		if j>0:
			for i in sides:
				var n := (i+1)%sides
				var hue := color.lightened(rough.randf_range(.006,.061))
				if j!=1: _triangle(st,prev[i],prev[n],ring[n],hue)
				if j!=rows: _triangle(st,prev[i],ring[n],ring[i],hue)
		prev = ring

func _triangle(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	var normal := (c-a).cross(b-a).normalized()
	if normal.length_squared() < .5: return
	if normal.y<0.: normal=-normal
	st.set_normal(normal)
	st.set_color(color.srgb_to_linear())
	for p: Vector3 in [a,b,c]: st.add_vertex(p)
	if bank_building: _bank_height(a,b,c)

func _bank_height(a: Vector3,b: Vector3,c: Vector3) -> void:
	# Roll against the art's upper surface without adding a world collider.
	var base := (Vector2(a.x,a.z)-HEIGHT_ORIGIN)/HEIGHT_STEP
	var u := Vector2(b.x-a.x,b.z-a.z)/HEIGHT_STEP
	var v := Vector2(c.x-a.x,c.z-a.z)/HEIGHT_STEP
	var cross_uv := u.cross(v)
	if absf(cross_uv)<.0001: return
	var lo := base.min(base+u).min(base+v).ceil()
	var hi := base.max(base+u).max(base+v).floor()
	for z in range(maxi(0,int(lo.y)),mini(HEIGHT_SIZE.y-1,int(hi.y))+1):
		for x in range(maxi(0,int(lo.x)),mini(HEIGHT_SIZE.x-1,int(hi.x))+1):
			var rel := Vector2(x,z)-base
			var s := rel.cross(v)/cross_uv
			var t := u.cross(rel)/cross_uv
			if s<0. or t<0. or s+t>1.: continue
			var at := z*HEIGHT_SIZE.x+x
			heights[at] = maxi(heights[at],roundi(1000.*(a.y+s*(b.y-a.y)+t*(c.y-a.y))))
