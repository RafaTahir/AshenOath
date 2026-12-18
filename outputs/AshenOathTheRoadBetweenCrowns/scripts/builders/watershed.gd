extends RefCounted

## Heights and planting are design data. Place two instanced stands on the
## outside of the collision ring. Neither the gameplay RNG nor the destination's
## navigation, gate or water surface is altered by this set dressing.
const Finish = preload("res://scripts/builders/weathered_frame.gd")
const FILE := "res://data/grounded_stands.json"
const HAZE := {
	"greyfen":["bdc997","d6ceaa"], "wychwood":["83a789","abc19a"],
	"deep_wood":["96af7f","aabc85"], "old_mill":["bab18d","ced08f"],
	"burned_farmstead":["a89986","bea166"], "marsh_crossing":["96b4a7","b3ba78"],
	"bandit_road":["aaa184","dcb278"], "vargan_approach":["9c9c90","ceab79"],
	"vargan_court":["918e84","b99c75"], "ruins":["a3b3a4","bfc684"],
	"hart_glade":["a8c9b6","d9e9a8"], "lantern_reach":["af968a","d2b770"],
	"hearthward":["b8ada4","d3bd98"]
}
static var _orchards:Dictionary={}

static func land(context:ZoneBuildContext,library:Node,extent:Vector2) -> void:
	var zone:=context.zone_id
	if not zone in HAZE or context.zone_root==null or context.zone_root.has_node("ValleyBeyond"):return
	if _orchards.is_empty():
		var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if raw is Dictionary:_orchards=raw
	if not _orchards.has(zone):
		push_error("Missing planting schedule for "+zone)
		return
	var grove:=Node3D.new()
	grove.name="ValleyBeyond"
	context.zone_root.add_child(grove)
	var mood:Array=HAZE[zone]
	var scale:=Vector3(extent.x/44.,.61 if zone in ["lantern_reach","marsh_crossing"] else 1.,extent.y/36.)
	var base:=context.dress_structure(grove,"march_hills",Vector3.ZERO,{"forest_ground":Color(mood[0])})
	if base!=null:base.scale=scale
	var tints:={"forest_ground":Color(mood[0]),"spray":Color(mood[1])}
	var planting:Dictionary=_orchards[zone]
	var quality:=context.quality_preset()
	Finish.batch(grove,library,quality,"ravine_ash",_trees(planting.ash),tints)
	Finish.batch(grove,library,quality,"earth_thorn",_trees(planting.hedge),tints)

static func _trees(entries:Array) -> Array[Transform3D]:
	var stamps:Array[Transform3D]=[]
	for item:Array in entries:
		var scale:=Vector3(item[3],item[4],item[3])
		var pivot:=Basis(Vector3.UP,item[2])*Basis.from_scale(scale)
		stamps.append(Transform3D(pivot,Vector3(item[0],-.05,item[1])))
	return stamps

static func understory(context:ZoneBuildContext,library:Node) -> void:
	if not is_instance_valid(context.zone_root):return
	var valley:=context.zone_root.get_node_or_null("ValleyBeyond") as Node3D
	if valley==null or valley.has_node("NearBank"):return
	var node:=Node3D.new()
	node.name="NearBank"
	valley.add_child(node)
	var zone:=context.zone_id
	var roots:Array[Transform3D]=[]
	var trees:=context.zone_root.get_node_or_null("BatchedTreeCollisions")
	if trees!=null:
		for item in trees.get_children():
			if not item is CollisionShape3D:continue
			var point:Vector3=trees.position+item.position
			point.y=0.
			var yaw:=point.x*.911+point.z*1.242
			roots.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*(.95+.16*cos(yaw))),point))
	if zone=="wychwood":_graft(context.zone_root,roots)
	var path:Array[Transform3D]=[]
	var dirt:=zone in ["old_mill","burned_farmstead","deep_wood","bandit_road"]
	if zone in ["wychwood","marsh_crossing","hart_glade"] or dirt:
		var verge:=2.73 if zone=="wychwood" else 2.12
		for x:float in [-1.,1.]:
			for i in range(-13,14):
				var z:=float(i)+.36*x
				if zone=="wychwood" and absf(z)<3.:continue
				var yaw:=z*3.+x*.8
				if sin(yaw*.26+1.)>.66:continue
				var centre:=Vector3((verge+.35+.42*sin(yaw))*x,.009,z)
				var scale:=Vector3(.79,.63 if dirt else 1.,.93)*(.84+.21*cos(yaw*.57))
				path.append(Transform3D(Basis(Vector3.UP,sin(yaw)*.59+(PI if x<0. else 0.))*Basis.from_scale(scale),centre))
	var tones:={"reed":Color("abbe8b") if not dirt else Color("cfb584"),"timber":Color("aa987c")}
	var quality:=context.quality_preset()
	Finish.batch(node,library,quality,"roots_and_fern",roots,tones,32.)
	Finish.batch(node,library,quality,"cocksfoot",path,tones,31.)

static func _graft(zone:Node3D,roots:Array[Transform3D]) -> void:
	# Preserve both prepared tiers and each instance's original orientation.
	# The reservation system can move a trunk, so use the position *after*
	# relocation. Keep the authored vertical layer and attach it to that tree.
	if roots.is_empty():return
	for layer:String in ["Lower","Upper"]:
		var path:="WychwoodAuthoredPresentation/WychwoodCanopy"+layer
		var batch:=zone.get_node_or_null(path) as MultiMeshInstance3D
		if batch==null:continue
		var stand:=batch.multimesh
		stand.custom_aabb=AABB()
		for i in stand.instance_count:
			var crown:=stand.get_instance_transform(i)
			var flat:=crown.origin*Vector3(1,0,1)
			var near:=roots[0].origin
			for anchor in roots:
				if flat.distance_squared_to(anchor.origin)<flat.distance_squared_to(near):
					near=anchor.origin
			var branch:=(flat-near).limit_length(.48 if layer=="Lower" else .75)
			crown.origin=near+branch+Vector3.UP*(crown.origin.y+.23*sin(float(i)*2.37))
			stand.set_instance_transform(i,crown)

static func reedbeds(context:ZoneBuildContext) -> void:
	var clumps:Array[Transform3D]=[]
	for pool:Vector4 in [Vector4(-8.,-6.,4.,3.5),Vector4(8.,2.,4.5,4.),Vector4(-9.,9.,3.5,2.5)]:
		for k in range(18):
			var angle:=float(k)*TAU/18.+.085*sin(pool.x*float(k))
			var offset:=Vector3(cos(angle)*pool.z,0.,sin(angle)*pool.w)
			var where:=Vector3(pool.x,.021,pool.y)+offset*(.93+.14*sin(angle*2.))
			# Maintain the service side and the dry approaches to the posts.
			if absf(where.x)<absf(pool.x) and cos(angle*3.1)<.62:continue
			if where.distance_squared_to(Vector3(-6.8,0.,7.7))<2.25:continue
			var height:=.65+.33*sin(angle*2.47+.5)
			clumps.append(Transform3D(Basis(Vector3.UP,angle)*Basis.from_scale(Vector3(.93,height,.81)),where))
	Finish.batch(context.zone_root,context.construction_host().world_materials,context.quality_preset(),"bullrush",clumps,{"reed":Color("a9a87c")})
