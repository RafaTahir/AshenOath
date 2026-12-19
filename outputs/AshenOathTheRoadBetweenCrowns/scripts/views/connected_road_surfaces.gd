extends RefCounted

## The same crest feeds the two sides of the bank and the real trimesh.
## Ease the high inside mitre down toward the road. Its former sharp peak
## hid the turn entirely when approached from below with a follow camera.
static func bank_station(inner: Vector3, outer: Vector3, progress: float, v: float, facing: bool) -> Vector3:
	var point:=inner.lerp(outer,v)
	var ridge:=outer if facing else inner
	var foot:=inner if facing else outer
	var mouth:=minf(progress,1.0-progress)
	var runout:=smoothstep(0.,.336,mouth)
	var shoulder:=1.0-smoothstep(0.,4.5,Vector2(ridge.x+3.96,ridge.z-.04).length())
	var far:=smoothstep(6.3,7.94,ridge.z)
	var crown:=ridge.y + sin(ridge.x*1.13+ridge.z*.67)*.17 + cos(ridge.x*.47-ridge.z*1.31)*.098
	crown-=(1.03*shoulder+.39*far)
	var height:=smoothstep(0.,1.,v if facing else 1.-v)
	point.y=lerpf(foot.y,crown,height*runout)
	var outward:=outer-inner
	outward.y=0.
	# Never push the bank onto the walking surface. Taper the ripple to
	# exactly zero on both boundaries so camera and support agree.
	if v>0.0 and v<1.0:
		point+=outward.normalized()*sin(v*PI)*(.092+.082*sin(point.x*2.1+point.z*1.7))
	return point

static func verge(context:ZoneBuildContext,path:Node3D,style:String) -> void:
	var vegetation:Color={"sanctuary":Color("bfd688"),"forest_cutting":Color("abbc74"),
		"haul_road":Color("cebb7a"),"watch_road":Color("e6c885"),
		"causeway":Color("ada36e")}.get(style,Color("b8bd8d"))
	context.dress_structure(path,"verge_stone",Vector3.ZERO,{"spray":vegetation,
		"reed":vegetation,"medieval_brick":Color("b6b199")},39.)

static func materials(context: ZoneBuildContext, stone: bool) -> Dictionary:
	# Staged and immediate construction share the same zone-owned finishes.
	var quality := context.quality_preset()
	var materials: Dictionary = context.scope.road_materials
	if str(materials.get("quality", "")) == quality:
		return materials
	var ground := context.make_world_material("cobblestone" if stone else "forest_ground", Color(0.43, 0.47, 0.40)).duplicate() as BaseMaterial3D
	var banks := context.make_world_material("medieval_brick" if stone else "forest_ground", Color(0.39, 0.43, 0.35)).duplicate() as BaseMaterial3D
	ground.cull_mode = BaseMaterial3D.CULL_DISABLED
	banks.cull_mode = BaseMaterial3D.CULL_DISABLED
	# No polished highlights on the clay of the banks, especially at dusk.
	banks.roughness=.965
	banks.metallic_specular=.11 if stone else .046
	ground.roughness=.94
	ground.metallic_specular=.142
	ground.emission_enabled = true
	ground.emission = Color(0.06, 0.07, 0.06)
	ground.emission_energy_multiplier = 0.2
	var timber := context.make_world_material("timber", Color(0.52, 0.45, 0.32))
	var masonry := context.make_world_material("medieval_brick", Color(0.60, 0.61, 0.55)).duplicate() as BaseMaterial3D
	masonry.cull_mode = BaseMaterial3D.CULL_DISABLED
	materials = {"quality": quality, "ground": preload("res://scripts/views/sheltered_ground.gd").bind(context.zone_id,ground), "banks": banks, "timber": timber, "masonry": masonry}
	context.scope.road_materials = materials
	return materials
