extends SceneTree

const MEDICINE := ["MedicineReady","SmellMedicine","AtTheSmell","RimAtLip","DrinkHalf","FromHerLip","LowerMedicine","TomasLook"]
const FINISH := {
	"MedicineClay":["#965f43","",.81], "InsideClay":["#8a5b47","",.68],
	"ClayFoot":["#754d39","",.89], "Medicine":["#675736","",.28],
	"Skin":["#f6e4d7","skin",.78], "Eyes":["#e5ded0","eyes",.47],
	"Brows":["#544137","",.90], "Hair":["#554033","",.85], "HairShade":["#694e3b","",.87],
	"Shift":["#d0c4a6","weave",.94], "LinenFacing":["#b7ab94","weave",.92],
	"Coverlet":["#637879","weave",.96], "Selvedge":["#959883","weave",.96],
	"Pillow":["#c9bb9c","weave",.95], "Pallet":["#938571","weave",.96],
}
var materials := {}
var textures := {}

func _initialize() -> void:
	var root := Node3D.new()
	root.name = "PellsKitchenPallet"
	var medicine_poses: Array = []
	var dose_poses: Array = []
	for id: String in MEDICINE:
		medicine_poses.append(_read(id))
		dose_poses.append(_read("Dose"+id))
	var figure := _mesh(_read("Looking"), _read("Keeping"), medicine_poses, MEDICINE)
	figure.name = "Pell"
	root.add_child(figure)
	figure.owner = root
	var pillows := _mesh(_read("Bedding"), {})
	pillows.name = "PalletAndPillows"
	root.add_child(pillows)
	pillows.owner = root
	var hand := _read("Marks")
	for key: String in hand:
		var marker := Marker3D.new()
		marker.name = "Paper" + key
		var axes: Array = hand[key].axes
		marker.transform = Transform3D(Basis(_v(axes[0]),_v(axes[1]),_v(axes[2])),_v(hand[key].position))
		root.add_child(marker)
		marker.owner = root
	var cup := _mesh(_read("Cup"),{})
	cup.name = "MedicineCup"
	cup.visible = false
	root.add_child(cup)
	cup.owner = root
	var liquid := _mesh(dose_poses[0],{},dose_poses.slice(1),MEDICINE.slice(1))
	liquid.name = "MedicineInCup"
	cup.add_child(liquid)
	liquid.owner = root
	var states := _read("MedicineMarks")
	var moments := {}
	for id: String in MEDICINE:
		var row := {}
		for key: String in states[id]:
			var item: Dictionary = states[id][key]
			row[key] = Transform3D(Basis(_v(item.axes[0]),_v(item.axes[1]),_v(item.axes[2])),_v(item.position))
		moments[id] = row
	figure.mesh.set_meta("medicine_poses",moments)
	var initial: Dictionary = moments[MEDICINE[0]]
	for key: String in initial:
		if key == "Cup":
			cup.transform = initial[key]
			continue
		var marker := Marker3D.new()
		marker.name = key
		marker.transform = initial[key]
		root.add_child(marker)
		marker.owner = root
	var scene := PackedScene.new()
	var result := scene.pack(root)
	if result == OK:
		result = ResourceSaver.save(scene,OS.get_cmdline_user_args()[0],ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	root.free()
	if result == OK: print("Built ", OS.get_cmdline_user_args()[0])
	else: push_error(error_string(result))
	quit(result)

func _read(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://" + id + ".json"))

func _v(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

func _xyz(a: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0,a.size(),3): out.append(Vector3(a[i],a[i+1],a[i+2]))
	return out

func _mesh(source: Dictionary, moved: Dictionary, extra: Array = [], names: Array = []) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	var target_poses: Array = []
	if not moved.is_empty():
		target_poses.append(moved)
		mesh.add_blend_shape("KeepTheBill")
	target_poses.append_array(extra)
	for id: String in names: mesh.add_blend_shape(id)
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	var extent := AABB()
	var measured := false
	for key: String in source:
		var part: Dictionary = source[key]
		var points := _xyz(part.p)
		var normals := _xyz(part.n)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(part.i)
		var uv := PackedVector2Array()
		for i in range(0,part.uv.size(),2): uv.append(Vector2(part.uv[i],part.uv[i+1]))
		arrays[Mesh.ARRAY_TEX_UV] = uv
		var shapes: Array[Array] = []
		if not measured and not points.is_empty():
			extent = AABB(points[0],Vector3.ZERO)
			measured = true
		for p in points: extent=extent.expand(p)
		for target: Dictionary in target_poses:
			var displaced := _xyz(target[key].p)
			var changed := _xyz(target[key].n)
			for p in displaced: extent=extent.expand(p)
			for i in displaced.size():
				displaced[i] -= points[i]
				changed[i] -= normals[i]
			var pose := []
			pose.resize(Mesh.ARRAY_MAX)
			pose[Mesh.ARRAY_VERTEX] = displaced
			pose[Mesh.ARRAY_NORMAL] = changed
			shapes.append(pose)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,shapes)
		var idx := mesh.get_surface_count()-1
		mesh.surface_set_name(idx,key)
		mesh.surface_set_material(idx,_material(key))
	if measured: mesh.custom_aabb = extent.grow(.001)
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	return visual

func _material(key: String) -> StandardMaterial3D:
	if materials.has(key): return materials[key]
	var row: Array = FINISH[key]
	var material := StandardMaterial3D.new()
	material.resource_name = "Pell · " + key
	material.albedo_color = Color(row[0])
	material.roughness = float(row[2])
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var name_: String = row[1]
	if not name_.is_empty():
		if not textures.has(name_):
			var image := Image.load_from_file("res://" + name_ + ".png")
			image.generate_mipmaps()
			var texture := PortableCompressedTexture2D.new()
			texture.set_keep_compressed_buffer(true)
			texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.84)
			textures[name_] = texture
		material.albedo_texture = textures[name_]
	materials[key] = material
	return material
