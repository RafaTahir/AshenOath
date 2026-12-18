extends RefCounted

## The nave is broken at both ends but has the same axis as the old hall.
## Two real plinths, two breached arches and six worn shafts. Leave the centre
## and the west road clear of branches, masonry and new quest conditions.
const Finish = preload("res://scripts/builders/weathered_frame.gd")
const RUIN_CANOPY := [Vector3(-15.,0.,-6.),Vector3(13.,0.,-9.),Vector3(14.,0.,3.),
	Vector3(13.,0.,13.5),Vector3(-14.,0.,13.),Vector3(-4.5,0.,-16.)]
const GLADE_CANOPY := [Vector3(-18.,0.,1.),Vector3(18.,0.,1.),Vector3(-12.,0.,-15.3),
	Vector3(12.,0.,-15.3),Vector3(-11.25,0.,14.1),Vector3(10.8,0.,14.7)]
const PILLARS:=[Vector3(-10.,0.,-10.),Vector3(-5.,0.,-11.),Vector3(5.,0.,-11.),
	Vector3(10.,0.,-10.),Vector3(-10.,0.,7.),Vector3(10.,0.,7.)]

static func canopy(context:ZoneBuildContext,ruined:bool) -> void:
	var poses:Array[Transform3D]=[]
	var points:=RUIN_CANOPY if ruined else GLADE_CANOPY
	var color:=Color("bfd47c") if ruined else Color("c3d891")
	for i in points.size():
		var origin:Vector3=points[i]
		var radius:=.86+.095*float(i%4)
		var basis:=Basis(Vector3.UP,(i+.132)*2.74)*Basis.from_scale(Vector3(radius,1.1-.125*(i%3),radius))
		poses.append(Transform3D(basis,origin))
		context.make_collision_box("OakTrunk",origin+Vector3(-.09,1.512,.034),Vector3(1.035*radius,3.026,1.026*radius))
	Finish.batch(context.zone_root,context.construction_host().world_materials,context.quality_preset(),"witness_oak",poses,{"spray":color})

static func choir(context:ZoneBuildContext) -> void:
	canopy(context,true)
	var tone:={"spray":Color("989d65"),"medieval_brick":Color("c2bdaf")}
	context.dress_structure(context.zone_root,"choir_tesserae")
	for side:float in [-1.,1.]:
		var plinth:=Vector3(side*8.,0.,-5. if side<0. else -4.)
		var wall:=context.dress_structure(context.zone_root,"choir_wall",plinth,tone)
		if wall!=null and side>0:wall.rotation.y=PI
		context.make_collision_box("BrokenWall",plinth+Vector3.UP*.884,Vector3(4.942,1.768,.716))
		var nave:=Vector3(0.,0.,side*8.)
		var arch:=context.dress_structure(context.zone_root,"choir_crossing",nave,tone)
		if arch!=null and side>0.:arch.rotation.y=PI
		for flank:float in [-1.,1.]:
			var pin:=nave+Vector3.RIGHT*(2.928*flank)
			context.make_collision_box("ChoirArchPier",pin+Vector3.UP*1.762,Vector3(.883,3.524,1.056))
			context.make_collision_box("ChoirArchFoot",pin+Vector3.UP*.253,Vector3(1.164,.499,1.197))
		context.make_collision_box("ChoirLedge",nave+Vector3.UP*5.351,Vector3(3.48,.415,.96))

static func columns(context:ZoneBuildContext) -> void:
	var poses:Array[Transform3D]=[]
	for index in PILLARS.size():
		var p:Vector3=PILLARS[index]
		var stretch:=.72+.14*((index*5)%4)
		poses.append(Transform3D(Basis(Vector3.UP,index*1.73)*Basis.from_scale(Vector3(1.,stretch,1.)),p))
		context.make_collision_box("StandingColumn",p+Vector3.UP*1.5*stretch,Vector3(.84,3.*stretch,.83))
	Finish.batch(context.zone_root,context.construction_host().world_materials,context.quality_preset(),"choir_pier",poses,{"spray":Color("bad176")})
