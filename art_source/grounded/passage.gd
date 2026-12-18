extends SceneTree
## Offline adjustment against the immutable pre-overhaul campaign pack.
## Full editor rebuilds use tools/build_record_archive.gd and the same
## prepared zone geometry factory. Vertex membership is by cabinet bounds.
const ARCHIVE:="assets_external/environment/props/RecordArchive_Authored.res"
const WALLS:="assets_external/environment/prepared/record_walls.res"

func _initialize() -> void:
	var home:=OS.get_environment("AO_STUDIO")+"/"
	for pack in ["opening","campaign"]:
		if not ProjectSettings.load_resource_pack(home+"native/"+pack+".pck",false):
			push_error(pack)
			quit(1)
			return
	var tools:=OS.get_environment("AO_PROJECT")+"/tools/"
	var factory:=load(tools+"prepared_zone_geometry_factory.gd") as Script
	if factory==null or not factory.can_instantiate():
		push_error("Missing geometry factory")
		quit(1)
		return
	var walls:ArrayMesh=factory.record_vault().record_walls
	var original:=load("res://"+ARCHIVE) as ArrayMesh
	var result:=ArrayMesh.new()
	result.resource_name=original.resource_name
	for key:StringName in original.get_meta_list():result.set_meta(key,original.get_meta(key))
	var moved:=[0,0]
	for i in original.get_surface_count():
		var arrays:=original.surface_get_arrays(i)
		var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var shifts:=PackedFloat32Array()
		shifts.resize(verts.size())
		for j in verts.size():
			var p:=verts[j]
			if p.z< -15.10 and p.x>3.70:
				var index:=0 if p.x<6.6 else 1
				var delta:float=-.88 if index==0 else .36
				shifts[j]=delta
				p.x+=delta
				verts[j]=p
				moved[index]+=1
		var ix:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		for j in range(0,ix.size(),3):
			if shifts[ix[j]]!=shifts[ix[j+1]] or shifts[ix[j]]!=shifts[ix[j+2]]:
				push_error("Unsplit cabinet triangle")
				quit(2)
				return
		arrays[Mesh.ARRAY_VERTEX]=verts
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},original.surface_get_format(i)&Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		result.surface_set_material(i,original.surface_get_material(i))
		result.surface_set_name(i,original.surface_get_name(i))
		print("Archive ",i," points ",verts.size()," triangles ",ix.size()/3)
	var models:={ARCHIVE:result,WALLS:walls}
	if moved.min()<1:
		push_error("Missing rows")
		quit(1)
		return
	print("Moved ",moved)
	for key:String in models:
		var name:=home+"patch/"+key
		DirAccess.make_dir_recursive_absolute(name.get_base_dir())
		var status:=ResourceSaver.save(models[key],name,ResourceSaver.FLAG_COMPRESS)
		print(key," ",status)
		if status!=OK:
			push_error(name)
			quit(1)
			return
	quit()
