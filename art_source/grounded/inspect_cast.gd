extends SceneTree
var base := OS.get_environment("AO_STUDIO") + "/"
var loader: ResourceFormatLoader
func _initialize() -> void:
	for file in DirAccess.get_files_at(base+"native"):
		if file.ends_with(".pck") and file != "index.pck":
			if not ProjectSettings.load_resource_pack(base+"native/"+file,false):
				push_error(file)
	loader = load("res://scripts/core/surface_texture_loader.gd").new()
	ResourceLoader.add_resource_format_loader(loader,true)
	call_deferred("inspect")

func file_json(path:String, value:Variant) -> void:
	var file:= FileAccess.open(base+path,FileAccess.WRITE)
	file.store_string(JSON.stringify(value))
	file.close()

func inspect() -> void:
	var all := {}
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	for r: Dictionary in rows.values():
		var id := str(r.source).get_file().left(3)
		if id in all: continue
		var node: Node3D = load(r.path).instantiate()
		root.add_child(node)
		var sk := node.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
		var bones: Dictionary = {}
		for i in sk.get_bone_count():
			var pos: Vector3 = sk.get_bone_global_rest(i).origin
			bones[sk.get_bone_name(i)]=[i, sk.get_bone_parent(i),pos.x,pos.y,pos.z]
		var stats: Dictionary = {"bones":bones,"surfaces":[],"animations":{},"external":r.animation_resources,"skin_bind_order":{}}
		for player:AnimationPlayer in node.find_children("*","AnimationPlayer",true,false):
			for clip in player.get_animation_list():
				var a := player.get_animation(clip)
				stats.animations[clip]=[a.length,a.get_track_count(),a.loop_mode]
		for path:String in r.animation_resources:
			var lib = load(path)
			if lib is AnimationLibrary:
				for clip in lib.get_animation_list():
					var a: Animation = lib.get_animation(clip)
					stats.animations[clip]=[a.length,a.get_track_count(),a.loop_mode]
		var dump := FileAccess.open(base+"out/"+id+".bin",FileAccess.WRITE)
		for m:MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
			if m.mesh == null: continue
			var bind := []
			if m.skin:
				for i in m.skin.get_bind_count():
					var name := str(m.skin.get_bind_name(i))
					if name.is_empty():name=str(sk.get_bone_name(m.skin.get_bind_bone(i)))
					bind.append(name)
			stats.skin_bind_order[m.name]=bind
			for surface in m.mesh.get_surface_count():
				var a:=m.mesh.surface_get_arrays(surface)
				var mat :=m.get_active_material(surface)
				var data := {"node":m.name,"surface":surface,"vertices":len(a[0]),"format":m.mesh.surface_get_format(surface),"material":mat.resource_name if mat else "","arrays":[],"bounds":str(m.get_aabb()),"transform":str(m.global_transform)}
				if mat is BaseMaterial3D:
					data.color=mat.albedo_color.to_html()
					data.roughness=mat.roughness
					data.metallic=mat.metallic
					data.use_color=mat.vertex_color_use_as_albedo
					data.normal=mat.normal_enabled
					if mat.albedo_texture:
						data.atlas=[mat.albedo_texture.get_width(),mat.albedo_texture.get_height()]
						data.texture=mat.albedo_texture.resource_path
				for s in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS,Mesh.ARRAY_INDEX]:
					if a[s] != null:
						var buf:PackedByteArray = a[s].to_byte_array()
						data.arrays.append([dump.get_position(),len(buf)])
						dump.store_buffer(buf)
					else: data.arrays.append([])
				stats.surfaces.append(data)
		dump.close()
		all[id]=stats
		print(id," ",bones.size()," ",stats.surfaces.size()," ",stats.animations.size())
		node.free()
	file_json("out/rigs.json",all)
	ResourceLoader.remove_resource_format_loader(loader)
	quit()
