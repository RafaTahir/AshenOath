extends SceneTree
## The standing village lineage is fitted in the original maker, including
## actual distal finger pads. All scene meshes can render without the donor.
const OUT := "harl_warms_elnas_shoes"
const STYLE := {
	"skin":["#f4ded1","skin",.74], "hair":["#6d5544","hair",.88], "brows":["#4d392c","",.95],
	"eyes":["#e8e2cb","eyes",.38], "shirt":["#95836b","linen",.92], "sleeves":["#b6a287","linen",.94],
	"breeches":["#5d6053","linen",.93], "boots":["#57473c","leather",.83],
	"chestnut":["#51392c","nap",.95], "umber":["#47342a","nap",.95],
	"hazel":["#755744","nap",.95], "gray":["#8a7968","nap",.96],
	"waist_seam":["#a28a65","",.95], "boot_dust":["#ac9f87","",.97],
	"upper":["#8c664b","leather",.82],"lining":["#75634e","leather",.93],
	"sole":["#513e2f","leather",.91],"heel":["#5b4433","leather",.90],
	"welt":["#826548","leather",.88],"thread":["#b19772","",.92],
	"scorch":["#412e24","leather",.98],"char":["#292522","",.96],"char_edge":["#6d5440","",.94],
	"slab":["#79766b","stone",.96],"chips":["#646055","stone",.98]
}
var cache: Dictionary = {}

func _xyz(a: Array) -> PackedVector3Array:
	var p := PackedVector3Array()
	for i in range(0,a.size(),3): p.append(Vector3(a[i],a[i+1],a[i+2]))
	return p

func _read(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://"+id+".json"))

func _mat(label: String) -> Material:
	var s: Array=STYLE[label]
	var mat:=StandardMaterial3D.new()
	mat.resource_name=label
	mat.albedo_color=Color(s[0])
	mat.roughness=float(s[2])
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var name_: String=s[1]
	if not name_.is_empty():
		if not cache.has(name_):
			var tex:=PortableCompressedTexture2D.new()
			var img:=Image.load_from_file("res://"+name_+".png")
			img.generate_mipmaps()
			tex.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.88)
			cache[name_]=tex
		mat.albedo_texture=cache[name_]
	return mat

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	var marks:=_read("Marks")
	for label: String in ["Figure","Left","Right","Stone"]:
		var base:=_read(label)
		var mesh:=ArrayMesh.new()
		mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_RELATIVE
		var stages:Array[Dictionary]=[]
		if label=="Figure":
			for key: String in ["OnTheStone","Withdrawn"]:
				mesh.add_blend_shape(key)
				stages.append(_read(key))
			for key: String in marks:
				mesh.set_meta(key,_xyz(marks[key]))
		for part: String in base:
			var s:Dictionary=base[part]
			var p:=_xyz(s.p)
			var n:=_xyz(s.n)
			var a: Array=[]
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX]=p
			a[Mesh.ARRAY_NORMAL]=n
			a[Mesh.ARRAY_INDEX]=PackedInt32Array(s.i)
			var uv:=PackedVector2Array()
			for i in range(0,s.uv.size(),2): uv.append(Vector2(s.uv[i],s.uv[i+1]))
			a[Mesh.ARRAY_TEX_UV]=uv
			var poses:Array[Array]=[]
			for stage: Dictionary in stages:
				var pos:=_xyz(stage[part].p)
				var nor:=_xyz(stage[part].n)
				for i in pos.size():
					pos[i]-=p[i]
					nor[i]-=n[i]
				var b: Array=[]
				b.resize(Mesh.ARRAY_MAX)
				b[Mesh.ARRAY_VERTEX]=pos
				b[Mesh.ARRAY_NORMAL]=nor
				poses.append(b)
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,poses)
			var index:=mesh.get_surface_count()-1
			mesh.surface_set_material(index,_mat(part))
			mesh.surface_set_name(index,part)
		var suffix := {"Figure":"","Left":"_left","Right":"_right","Stone":"_stone"}[label] as String
		mesh.resource_name=label+" – Harl by the hearth"
		var err:=ResourceSaver.save(mesh,args[0]+suffix+".res",ResourceSaver.FLAG_BUNDLE_RESOURCES|ResourceSaver.FLAG_COMPRESS)
		if err!=OK:
			push_error(error_string(err))
			quit(err)
			return
		print("Baked ",mesh.resource_name)
	quit(0)
