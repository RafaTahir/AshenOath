extends RefCounted
## Additional hand-dressed Quality surfaces. Keep the order and count of the
## scene generator draws unchanged so clues, trees and NPCs remain stable.
const Finish=preload("res://scripts/builders/weathered_frame.gd")
const Deposits=preload("res://scripts/builders/road_deposition.gd")

const Api = preload("res://scripts/core/zone_construction_api.gd")
const Scope = preload("res://scripts/core/zone_instance_scope.gd")
var _host: Api
var _scope: Scope
func _init(host: Api, scope: Scope) -> void:
	_host = host
	_scope = scope

func _bank(spot:Vector3,depth:float) -> Vector3:
	var z:float=_host._river_center()
	if absf(spot.z-z)<2.46+depth:
		spot.z=z+(2.5+depth)*(-1. if spot.z<z else 1.)
		if absf(spot.x)<2.68:
			spot.x=signf(spot.x+.00001)*(2.87+.13*sin(spot.z))
	return spot

func greyfen() -> void:
	if str(_host.settings.settings.get("quality_preset", "balanced")) != "quality":
		return
	var marker = Node3D.new()
	marker.name = "QualityGreyfenVisualOverhaul"
	_scope.zone_root.add_child(marker)
	var rain:=preload("res://scripts/builders/road_deposition.gd").new()
	var leaves:=preload("res://scripts/builders/road_deposition.gd").new()
	for z in [-13.0, -10.5, -8.0, -5.5, -3.0, -0.5, 2.0, 4.5, 7.0, 9.5, 12.0]:
		var wet:=Vector3(_host._scene_randf_range(-.45,.45),.043,z)
		var dimensions:=Vector3(_host._scene_randf_range(.55,1.35),.012,_host._scene_randf_range(.42,1.15))
		rain.sheen(_bank(wet,dimensions.z*.5+.18),dimensions)
		var shed:=Vector3(_host._scene_randf_range(-1.9,1.9),.047,z+_host._scene_randf_range(-.75,.75))
		dimensions=Vector3(_host._scene_randf_range(.18,.55),.012,_host._scene_randf_range(.08,.20))
		leaves.scatter(_bank(shed,dimensions.z*.5+.18),dimensions)
	rain.finish(marker,"QualityWetRoadSheen",.33)
	leaves.finish(marker,"QualityRoadLeafLitter",.86)
	for pos in [Vector3(-5.8,0,2.5), Vector3(-7.0,0,-3.2), Vector3(7.2,0,-0.2), Vector3(9.8,0,1.8), Vector3(-10.0,0,8.8), Vector3(11.2,0,-7.4)]:
		_host._make_quality_survival_cluster(pos)
	for pos in [Vector3(4.0,0,-6.0), Vector3(5.2,0,-4.5), Vector3(7.5,0,-7.2), Vector3(6.8,0,-5.8)]:
		_host._make_fake_light_pool("QualityShrineCandlePool", pos + Vector3(0, 0.038, 0), Vector3(1.05, 0.016, 0.64), Color(0.34, 0.19, 0.07))
	var weeds:Array[Transform3D]=[]
	for pos:Vector3 in [Vector3(-3.2,0,-12.5), Vector3(3.4,0,-11.6), Vector3(-3.6,0,-9.2), Vector3(3.2,0,-7.8), Vector3(-3.1,0,-4.8), Vector3(3.5,0,-2.0)]:
		var size:float=_host._scene_randf_range(.26,.46)
		weeds.append(Transform3D(Basis(Vector3.UP,pos.z).scaled(Vector3.ONE*size/.355),pos))
	Finish.batch(marker,_host.world_materials,"quality","wild_sorrel",weeds,{},28.)
	_host._make_light("QualityShrineWarmth", Vector3(5.5, 2.7, -5.9), Color(1.0, 0.50, 0.20), 1.2)
	_host._make_light("QualityVillageColdEdge", Vector3(-10.0, 3.8, -8.0), Color(0.22, 0.32, 0.46), 1.1)

func wychwood() -> void:
	if str(_host.settings.settings.get("quality_preset", "balanced")) != "quality":
		return
	var marker = Node3D.new()
	marker.name = "QualityWychwoodVisualOverhaul"
	_scope.zone_root.add_child(marker)
	var rain:=Deposits.new()
	var roots:Array[Transform3D]=[]
	for z:float in [12.,9.5,7.,4.5,2.,-.5,-3.,-5.5,-8.]:
		var wet:=Vector3(_host._scene_randf_range(-.55,.55),.059,z)
		var size:=Vector3(_host._scene_randf_range(.70,1.55),.012,_host._scene_randf_range(.42,1.05))
		rain.sheen(_bank(wet,size.z*.5),size)
		var pos:=Vector3(_host._scene_randf_range(-2.3,2.3),.011,z+_host._scene_randf_range(-.6,.6))
		var span:float=_host._scene_randf_range(.95,1.8)
		var tilt:=Basis(Vector3.UP,.41*sin(z*3.))*Basis.from_scale(Vector3(span,1.,1.))
		roots.append(Transform3D(tilt,_bank(pos,.47)))
	rain.finish(marker,"QualityWychwoodWetMud",.43)
	Finish.batch(marker,_host.world_materials,"quality","alder_toe",roots,{},32.)
	for z in [10.5, 7.5, 4.5, 1.5, -1.5, -4.5, -7.5]:
		_host._make_deadfall(Vector3(-5.8 + _host._scene_randf_range(-0.4, 0.2), 0, z))
		_host._make_deadfall(Vector3(5.8 + _host._scene_randf_range(-0.2, 0.4), 0, z + _host._scene_randf_range(-0.3, 0.3)))
		_host._make_tree(Vector3(-10.4, 0, z + _host._scene_randf_range(-0.5, 0.5)))
		_host._make_tree(Vector3(10.4, 0, z + _host._scene_randf_range(-0.5, 0.5)))
	var soils:=Deposits.new()
	for pos:Vector3 in [Vector3(-2.2,0,6.7),Vector3(2.6,0,4.6),Vector3(-2.8,0,1.2),Vector3(2.9,0,-1.8)]:
		soils.stain(_bank(pos+Vector3.UP*.067,.36),Color(.101,.079,.047,.69))
	for pos:Vector3 in [Vector3(-4.8,0,-5.8),Vector3(4.6,0,-6.4),Vector3(-2.6,0,-8.8),Vector3(2.8,0,-8.3),Vector3(0.,0,-6.2)]:
		soils.stain(pos+Vector3.UP*.072,Color(.182,.058,.029,.76))
	soils.finish(marker,"QualityClearingBloodMud",.78)
	for pos in [Vector3(-7.0,0,-10.4), Vector3(7.2,0,-10.0), Vector3(-6.8,0,-4.8), Vector3(6.7,0,-4.2)]:
		_host._make_fog_sheet(pos + Vector3(0, 0.85, 0), Vector3(4.4, 0.72, 1.45), Color(0.10, 0.18, 0.16, 0.18))
	var posts:Array[Transform3D]=[]
	for pos:Vector3 in [Vector3(-8.2,0,13.),Vector3(8.,0,12.8),Vector3(-6.5,0,8.8)]:
		posts.append(Transform3D(Basis(Vector3.UP,pos.z*1.52),pos))
	Finish.batch(marker,_host.world_materials,"quality","split_wayboard",posts,{},36.)
	_host._make_light("QualityForestBlueRim", Vector3(0, 3.6, -6.5), Color(0.22, 0.42, 0.58), 1.4)
	_host._make_light("QualityGateLastWarmth", Vector3(0, 2.6, 11.6), Color(1.0, 0.42, 0.14), 1.0)
