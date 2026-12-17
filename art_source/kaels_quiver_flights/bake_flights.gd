extends SceneTree

const SOURCE := "res://assets/characters/kael_arrow.glb"
const OUT := "res://assets/characters/kaels_road_fletching.res"
const Arrow = preload("res://scripts/arrow_visual.gd")
const FINISH = preload("res://scripts/views/kaels_road_fletching.gdshader")
const ROWS := 32
const COLUMNS := 4

func _initialize() -> void:
	var actor := (load(SOURCE) as PackedScene).instantiate() as Node3D
	var original := Arrow.shaft_mesh(actor).mesh as ArrayMesh
	var mesh := ArrayMesh.new()
	mesh.resource_name="Kael’s carried arrows"
	# The cut is inside the leather for every seat, even at the lowest lip.
	# Retain the original nock and its lashings; the unseen points need no draw.
	for i in original.get_surface_count():
		var mat := original.surface_get_material(i)
		if i==Arrow.FLIGHTS:
			_sew_vanes(mesh,original.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
			continue
		var arrays := original.surface_get_arrays(i)
		var p: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var tri: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var visible := PackedInt32Array()
		for j in range(0,tri.size(),3):
			if minf(p[tri[j]].y,minf(p[tri[j+1]].y,p[tri[j+2]].y))<-.44:
				visible.append_array(tri.slice(j,j+3))
		if visible.is_empty(): continue
		for j in p.size(): p[j].y=minf(p[j].y,-.44)
		arrays[Mesh.ARRAY_VERTEX]=p
		arrays[Mesh.ARRAY_INDEX]=visible
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var slot:=mesh.get_surface_count()-1
		mesh.surface_set_name(slot,mat.resource_name)
		mesh.surface_set_material(slot,mat.duplicate(false))
	var result:=ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS)
	if result==OK: print("Cooked carried arrow shafts and both reserve silhouettes: ",FileAccess.get_size(OUT)," bytes.")
	actor.free()
	quit(result)

func _sew_vanes(mesh: ArrayMesh, original: PackedVector3Array) -> void:
	# Recover the rail through each full feather from the retained GLB: four
	# heights with a bound root and tip, and the two outer points in between.
	var rails: Array[Dictionary]=[{}, {}, {}]
	for p in original:
		var angle:=atan2(p.z,p.x)
		var vane:=posmod(roundi(angle/(TAU/3.)),3)
		var depth:=Vector2(p.x,p.z).length()
		var rail: Dictionary=rails[vane]
		if not rail.has(p.y): rail[p.y]={"r":0.,"sum":Vector2.ZERO,"count":0}
		var row: Dictionary=rail[p.y]
		row.r=maxf(row.r,depth)
		if depth>.03:
			row.sum+=Vector2(p.x,p.z).normalized()
			row.count+=1
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var ids:=PackedVector2Array()
	var near_faces:=PackedInt32Array()
	var far_faces:=PackedInt32Array()
	for vane in rails.size():
		var rail: Dictionary=rails[vane]
		var keys:=rail.keys()
		keys.sort()
		if keys.size()<4: continue
		var direction:=Vector2.ZERO
		for h: float in keys: direction+=Vector2(rail[h].sum)
		direction=direction.normalized()
		var outward:=Vector3(direction.x,0,direction.y)
		var side:=Vector3.UP.cross(outward)
		var start:=vertices.size()
		for j in range(ROWS+1):
			var t:=float(j)/ROWS
			var y:=lerpf(keys.front(),keys.back(),t)
			var section:=1
			while section<keys.size()-1 and float(keys[section])<y: section+=1
			var prev:float=keys[section-1]
			var next:float=keys[section]
			var radius:=lerpf(rail[prev].r,rail[next].r,inverse_lerp(prev,next,y))
			for k in COLUMNS:
				var w:float=[0.,.15,.59,1.][k]
				var ripple:=1.-.023*(.5+.5*cos(j*2.09+vane))*sin(t*PI)
				var r:=lerpf(.0101,radius*ripple,w)
				var camber:=sin(w*PI)*.0024*sin(PI*t)
				vertices.append(outward*r+Vector3.UP*y+side*camber)
				normals.append((side-outward*(.07*cos(w*PI)*sin(t*PI))).normalized())
				uv.append(Vector2(t,w))
				ids.append(Vector2(vane,0))
		for j in ROWS:
			for k in COLUMNS-1: _quad(near_faces,start+j*COLUMNS+k,1,COLUMNS)
		for j in range(0,ROWS,4): _quad(far_faces,start+j*COLUMNS,COLUMNS-1,COLUMNS*4)
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=ids
	arrays[Mesh.ARRAY_INDEX]=near_faces
	var index:=mesh.get_surface_count()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{.012:far_faces})
	# The shared road shader is preloaded from the root pack. Bundling a
	# second copy emits a broken external slot in Godot 4.6.3.
	var mat:=ShaderMaterial.new()
	mat.shader=FINISH
	mat.resource_name="Kael's road feathers"
	mesh.surface_set_material(index,mat)
	mesh.surface_set_name(index,"RoadFlights")

func _quad(dest: PackedInt32Array, a: int, across: int, down: int) -> void:
	dest.append_array(PackedInt32Array([a,a+across,a+down,a+across,a+across+down,a+down]))
