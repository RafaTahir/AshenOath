extends RefCounted

## Geometry survey for the offline sky-visibility bake and visual road check.
## No game imports reference this file. Everything is stored in zone space.
func write(area:Node3D, atlas:Script, zone:String, folder:String) -> void:
	if DisplayServer.get_name()=="headless":
		push_error("Use the Compatibility viewer. The dummy renderer drops instance matrices.")
		return
	var path:=folder+zone
	var data:=FileAccess.open(path+".bin",FileAccess.WRITE)
	var table:={}
	var roads:={}
	var records:=[]
	var to_local:=area.global_transform.affine_inverse()
	for edge:Dictionary in atlas.connections(zone):
		var line:=[]
		for point:Vector3 in atlas.connector_points(edge):
			line.append([point.x,point.y,point.z])
		roads[edge.target]=line
	for node:GeometryInstance3D in area.find_children("*","GeometryInstance3D",true,false):
		if not node.is_visible_in_tree():continue
		var mesh:Mesh
		var group:MultiMesh=null
		if node is MeshInstance3D:mesh=node.mesh
		elif node is MultiMeshInstance3D and node.multimesh:
			group=node.multimesh
			mesh=group.mesh
		if mesh==null or mesh is ImmediateMesh or mesh is TextMesh:continue
		var transform:Transform3D=to_local*node.global_transform
		var key:=str(mesh.get_instance_id())
		if not table.has(key):
			var layers:=[]
			for k in mesh.get_surface_count():
				var pieces:=mesh.surface_get_arrays(k)
				if pieces.is_empty() or not pieces[Mesh.ARRAY_VERTEX] is PackedVector3Array:continue
				if pieces[Mesh.ARRAY_BONES]!=null:continue
				var xyz:PackedVector3Array=pieces[Mesh.ARRAY_VERTEX]
				if xyz.size()<3:continue
				var off:=data.get_position()
				data.store_buffer(xyz.to_byte_array())
				var idx:=0
				if pieces[Mesh.ARRAY_INDEX]!=null:
					var faces:PackedInt32Array=pieces[Mesh.ARRAY_INDEX]
					data.store_buffer(faces.to_byte_array())
					idx=faces.size()
				layers.append([off,xyz.size(),idx,mesh.surface_get_name(k) if mesh is ArrayMesh else ""])
			table[key]=[mesh.resource_path,layers]
		if table[key][1].is_empty():continue
		var pose:=[]
		if group:
			if group.transform_format!=MultiMesh.TRANSFORM_3D:continue
			for i in group.instance_count:
				pose.append(_pose(transform*group.get_instance_transform(i)))
		else:pose.append(_pose(transform))
		var finish:=""
		if node.material_override!=null:finish=node.material_override.resource_name
		records.append([str(area.get_path_to(node)),key,finish,pose])
	data.close()
	var doc:=FileAccess.open(path+".json",FileAccess.WRITE)
	doc.store_string(JSON.stringify({"roads":roads,"table":table,"items":records}))
	doc.close()

func _pose(p:Transform3D) -> Array:
	return [p.basis.x.x,p.basis.x.y,p.basis.x.z,p.basis.y.x,p.basis.y.y,p.basis.y.z,
			p.basis.z.x,p.basis.z.y,p.basis.z.z,p.origin.x,p.origin.y,p.origin.z]
