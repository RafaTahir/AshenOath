extends SceneTree

## Re-skin the original M17 foot without exporting a second surface, shell,
## atlas or actor. The six new controls inherit the native Body joint.
const SOURCE := "res://assets_external/characters_prepared/monsters/278595ed8d6f43fe46e39d74.scn"
const OUTPUT := "res://assets/characters/cairn_mother_travelling_foot.res"
const CONTROL_NAMES := ["SoleRightHeel", "SoleRightWaist", "SoleRightToe",
	"SoleLeftHeel", "SoleLeftWaist", "SoleLeftToe"]

func _initialize() -> void:
	var animal := (load(SOURCE) as PackedScene).instantiate()
	var body := animal.find_child("M17_RuntimeAssembly", true, false) as MeshInstance3D
	var error := sculpt(body) if body != null and body.skin != null else ERR_INVALID_DATA
	animal.free()
	if error != OK: push_error("Could not fit M17's muscular foot: "+error_string(error))
	quit(error)

func sculpt(body: MeshInstance3D) -> int:
	var mesh := body.mesh as ArrayMesh
	if mesh == null or mesh.get_surface_count()!=1 or mesh.get_blend_shape_count()!=0: return ERR_INVALID_DATA
	var a := mesh.surface_get_arrays(0)
	var p:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var slots:PackedInt32Array=a[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
	if slots.size()!=4*p.size(): return ERR_INVALID_DATA
	var parent := -1
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i)==&"Body": parent=i
	if parent<0: return ERR_INVALID_DATA
	var first := body.skin.get_bind_count()
	var pieces := islands(p,indices)
	var roots:PackedInt32Array=pieces.roots
	var regions:Dictionary=pieces.regions
	var selected := {}
	for key:int in regions:
		var bounds:AABB=regions[key]
		# The broad sole reaches the tip of the tail. The fleshy forebody
		# and the tiny toe folds overlap it; the mineral spiral is separate.
		var sole:=bounds.size.z>2.9 and bounds.size.y<.53 and bounds.position.y<.035
		var mantle:=bounds.position.z>.18 and bounds.end.z>1.20 and bounds.position.y<.04 and bounds.size.y<.90
		var toe:=bounds.position.z>1.1 and bounds.end.y<.21 and bounds.size.y>.015
		if sole or mantle or toe: selected[key]=true
	var changed:=PackedInt32Array()
	for i in p.size():
		if not selected.has(roots[i]):continue
		var pt:=p[i]
		# Keep the central sole planted, the mantle tucked under the spiral,
		# and the jaw/eyes on their original skin. The little asymmetrical
		# furrows vary how strongly the skirt bears down in the same push.
		var low:=smoothstep(.023,.080,pt.y)*(1.-smoothstep(.147,.291,pt.y))
		var flank:=smoothstep(.045,.405,absf(pt.x))
		var rib:=.86+.14*cos((pt.z+.04*sin(11.*pt.x))*15.8+(.73 if pt.x>0. else 0.))
		var amount:=low*flank*rib
		if amount<.0005:continue
		var old:Dictionary={}
		for j in 4:
			var w:=weights[4*i+j]
			if w>.00001: old[slots[4*i+j]]=w
		var body_weight:=float(old.get(parent,0.))
		if body_weight<.46 or old.size()>2:continue
		var spread:=amount*body_weight
		var station:=clampf((pt.z+1.13)/1.06,0.,2.)
		var lower:=mini(1,floori(station))
		var t:=smoothstep(0.,1.,station-lower)
		var side:=3 if pt.x>0. else 0
		old[parent]=body_weight-spread
		old[first+side+lower]=spread*(1.-t)
		old[first+side+lower+1]=spread*t
		var j:=0
		for key:int in old:
			if float(old[key])<=.000001:continue
			slots[4*i+j]=key
			weights[4*i+j]=old[key]
			j+=1
		while j<4:
			slots[4*i+j]=0
			weights[4*i+j]=0.
			j+=1
		changed.append(i)
	if changed.is_empty():return ERR_INVALID_DATA
	a[Mesh.ARRAY_BONES]=slots
	a[Mesh.ARRAY_WEIGHTS]=weights
	var native:Dictionary=mesh.get("_surfaces")[0]
	var fitted:=ArrayMesh.new()
	fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},int(native.format))
	var stream:Dictionary=fitted.get("_surfaces")[0]
	if stream.vertex_count!=native.vertex_count or stream.format!=native.format: return ERR_INVALID_DATA
	# Use the GPU's native packed skin stream; original positions, normals,
	# tangents, atlas attributes, material, LODs and index buffers stay shared.
	var cut:=Resource.new()
	cut.resource_name="The living margin of the Cairn Mother's foot"
	cut.set_meta("controls",PackedStringArray(CONTROL_NAMES))
	cut.set_meta("parent_slot",parent)
	cut.set_meta("first_slot",first)
	cut.set_meta("original_skin",hash(native.skin_data))
	cut.set_meta("original_geometry",hash(native.vertex_data))
	var before:PackedByteArray=native.skin_data
	var after:PackedByteArray=stream.skin_data
	if before.size()!=after.size() or before.size()!=16*p.size(): return ERR_INVALID_DATA
	# Only changed rows travel in the asset. Preserve every other byte of
	# the imported palette, including its original weight quantization.
	var runs:=PackedInt32Array()
	var data:=PackedByteArray()
	var start:=changed[0]
	var end:=start
	for v in changed:
		if v>end:
			runs.append(start*16)
			runs.append((end-start)*16)
			data.append_array(after.slice(start*16,end*16))
			start=v
		end=v+1
	runs.append(start*16)
	runs.append((end-start)*16)
	data.append_array(after.slice(start*16,end*16))
	cut.set_meta("runs",runs)
	cut.set_meta("rows",data)
	var bounds:Array=native.bone_aabbs.duplicate()
	var actual:Array=stream.bone_aabbs
	while bounds.size()<first: bounds.append(AABB())
	for i in CONTROL_NAMES.size():
		bounds.append((actual[first+i] as AABB).grow(.125))
	cut.set_meta("bone_bounds",bounds)
	var err:=ResourceSaver.save(cut,OUTPUT,ResourceSaver.FLAG_COMPRESS)
	if err==OK:print("Cairn Mother: ",changed.size()," original foot vertices fitted to six side controls; native skin ",FileAccess.get_file_as_bytes(OUTPUT).size()," bytes")
	return err

func root_of(forest:PackedInt32Array,key:int)->int:
	while forest[key]!=key:
		forest[key]=forest[forest[key]]
		key=forest[key]
	return key

func islands(points:PackedVector3Array,indices:PackedInt32Array)->Dictionary:
	var equals:Dictionary={}
	var forest:=PackedInt32Array()
	forest.resize(points.size())
	for i in points.size():
		var key:Vector3=points[i].snappedf(.00004)
		forest[i]=equals.get(key,i)
		equals[key]=forest[i]
	for i in range(0,indices.size(),3):
		var first:=root_of(forest,indices[i])
		forest[root_of(forest,indices[i+1])]=first
		forest[root_of(forest,indices[i+2])]=first
	var boxes:Dictionary={}
	for i in points.size():
		var key:=root_of(forest,i)
		forest[i]=key
		boxes[key]=(boxes[key] as AABB).expand(points[i]) if boxes.has(key) else AABB(points[i],Vector3.ZERO)
	return {"roots":forest,"regions":boxes}
