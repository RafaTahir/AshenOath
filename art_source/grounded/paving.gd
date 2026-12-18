extends SceneTree

## Rebuild just the two lateral roads. Fail if any other geometry changed.
func _initialize() -> void:
	var home:=OS.get_environment("AO_STUDIO")+"/"
	ProjectSettings.load_resource_pack(home+"native/opening.pck",false)
	var factory:=load(OS.get_environment("AO_PROJECT")+"/tools/prepared_zone_geometry_factory.gd") as Script
	if factory==null or not factory.can_instantiate():
		quit(1)
		return
	var scene:=load("res://scenes/runtime/greyfen_gameplay_core.tscn") as PackedScene
	var district:=scene.instantiate()
	for route:String in ["PavedRoadMain","PavedRoadVillage","PavedRoadCastle"]:
		var node:=district.get_node(route) as MeshInstance3D
		var path:="assets_external/environment/prepared/greyfen_"+route+".res"
		var prior:=load("res://"+path) as ArrayMesh
		var mesh:ArrayMesh=factory._make_greyfen_road_surface(node.scale,node.position)
		var old:=prior.surface_get_arrays(0)
		var fit:=mesh.surface_get_arrays(0)
		for key in Mesh.ARRAY_INDEX:
			if old[key]!=fit[key]:
				push_error("Road attribute changed "+route+" "+str(key))
				quit(1)
				return
		var faces:PackedInt32Array=fit[Mesh.ARRAY_INDEX]
		var pts:PackedVector3Array=fit[Mesh.ARRAY_VERTEX]
		var changed:=0
		for j in range(0,faces.size(),3):
			var a:=pts[faces[j]]
			var b:=pts[faces[j+1]]
			var c:=pts[faces[j+2]]
			if (c-a).cross(b-a).y<=.0:
				push_error("Road still inverted "+route)
				quit(1)
				return
			if old[Mesh.ARRAY_INDEX][j+1]!=faces[j+1]:changed+=1
		print(route," ",changed,"/",faces.size()/3)
		if changed>0:
			DirAccess.make_dir_recursive_absolute((home+"patch/"+path).get_base_dir())
			if ResourceSaver.save(mesh,home+"patch/"+path,ResourceSaver.FLAG_COMPRESS)!=OK:push_error(path)
	district.free()
	quit()
