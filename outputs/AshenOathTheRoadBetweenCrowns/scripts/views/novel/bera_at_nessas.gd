extends RefCounted

const STATION := "novel_boots_and_supper_1"
const SCENE := "res://assets/narrative_props/greyfen/bera_at_nessas.tscn"
const PLACE := ^"BeraAtThePot"
const Table = preload("res://scripts/builders/novel/tabletop.gd")
const Baker = preload("res://scripts/views/novel/nessa_slips_a_roll.gd")
var baker: Baker
var cast: Node3D
var bera: MeshInstance3D
var still := false
var broom: Node3D
var bread: Node3D
var broom_on_chair: Transform3D
var broom_in_hand: Transform3D
var parcel_on_table: Transform3D
var parcel_in_hand: Transform3D

## A child of the soup station inherits the same visibility on Continue,
## after the meal, and when the station's zone is cached.
static func stand_at(area: Node3D) -> void:
	if area.has_node(PLACE) or not ResourceLoader.exists(SCENE,"PackedScene"): return
	var scene := load(SCENE) as PackedScene
	if scene==null: return
	var cast_at := scene.instantiate() as Node3D
	if cast_at==null: return
	var person := cast_at.get_node("StreetSweeper") as MeshInstance3D
	var facing: Vector3=person.mesh.get_meta("forward",Vector3.FORWARD)
	person.rotation.y=-atan2(facing.x,facing.z)
	var brush := cast_at.get_node("StreetBroom") as Node3D
	brush.transform=person.mesh.get_meta("broom_waiting")
	var packet := cast_at.get_node("BreadForTheHouse") as Node3D
	packet.transform=person.mesh.get_meta("bread_waiting")
	cast_at.position=Vector3(-.90,0,.26)
	# Turn towards Nessa's existing counter to the east of the soup pot.
	cast_at.rotation.y=1.08
	area.add_child(cast_at)
	_chair(cast_at,brush.transform)
	_bread_board(cast_at,packet.transform)

static func _chair(parent: Node3D, brush: Transform3D) -> void:
	var chair := Node3D.new()
	chair.name="ChairByTheBroom"
	# The top of the chair back meets the shaft at the near upright.
	var shaft := brush.basis.y
	var touch := brush.origin+shaft*((.79-brush.origin.y)/shaft.y)
	var outside := signf(touch.x)
	chair.position=Vector3(touch.x+.209*outside,0,touch.z+.177)
	parent.add_child(chair)
	var ash := Color("#69513b")
	for side: float in [-1.,1.]:
		for end: float in [-1.,1.]:
			var height := .82 if end<0. else .39
			Table.box(chair,Vector3(.185*side,height*.5,.177*end),Vector3(.036,height,.036),ash)
	for i in 4:
		Table.box(chair,Vector3(-.157+i*.105,.391,0),Vector3(.103,.034,.425),ash.lightened(.025*(i%2)))
	for y: float in [.67,.776]:
		Table.box(chair,Vector3(0,y,-.177),Vector3(.394,.055,.032),ash)

static func _bread_board(parent: Node3D, packet: Transform3D) -> void:
	var board := Node3D.new()
	board.name="NessasBreadboard"
	parent.add_child(board)
	board.transform=packet
	var oak := Color("#896f53")
	# The bundle overhangs the near lip so Bera can slide a palm under it.
	Table.box(board,Vector3(0,-.017,-.119),Vector3(.35,.032,.245),oak)
	var height := packet.origin.y-.035
	for x: float in [-.132,.132]:
		for z: float in [-.21,-.047]:
			Table.box(board,Vector3(x,-.034-height*.5,z),Vector3(.03,height,.031),oak.darkened(.16))
	for x: float in [-.075,.075]:
		Table.box(board,Vector3(x,-.006,.015),Vector3(.014,.012,.082),oak.lightened(.05))

static func begin(layer: Node, area: Node3D):
	var take := new()
	take.cast=area.get_node_or_null(PLACE)
	if not is_instance_valid(take.cast) or not take.cast.is_visible_in_tree(): return null
	take.bera=take.cast.get_node("StreetSweeper")
	if take.bera.mesh.get_blend_shape_count()<3: return null
	take.broom=take.cast.get_node("StreetBroom")
	take.bread=take.cast.get_node("BreadForTheHouse")
	take.broom_on_chair=take.bera.mesh.get_meta("broom_waiting")
	take.broom_in_hand=take.bera.mesh.get_meta("broom_held")
	take.parcel_on_table=take.bera.mesh.get_meta("bread_waiting")
	take.parcel_in_hand=take.bera.mesh.get_meta("bread_held")
	var settings: Node=layer.game.input_router.settings_manager
	take.still=settings!=null and bool(settings.settings.get("reduced_motion",false))
	take.advance(0.)
	return take

func advance(fraction: float) -> void:
	if not is_instance_valid(bera): return
	var reach := 1. if still else smoothstep(.02,.43,fraction)
	var lift := 1. if still else smoothstep(.47,.88,fraction)
	bera.set_blend_shape_value(1,reach*(1.-lift))
	bera.set_blend_shape_value(2,lift)
	broom.transform=broom_on_chair.interpolate_with(broom_in_hand,lift)
	bread.transform=parcel_on_table.interpolate_with(parcel_in_hand,lift)

func cancel_work() -> void:
	if not is_instance_valid(bera): return
	bera.set_blend_shape_value(1,0.)
	bera.set_blend_shape_value(2,0.)
	broom.transform=broom_on_chair
	bread.transform=parcel_on_table

static func passage(state: Node) -> Dictionary:
	if state.get_flag("novel_edition",0)!=1 or state.get_flag("novel_done_boots_and_supper",false): return {}
	if int(state.get_flag("novel_step_boots_and_supper",0))!=1: return {}
	return {"shots":[{"site_arrangement":new(),"subject":"node:StreetSweeperAtBreakfast","framing":"reaction",
		"include_player":false,"distance":1.57,"target_height":0.,"elevation_degrees":3.0,"seconds":1.65,
		"caption":"Nessa asks why Bera hasn’t mended her boot."}]}

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id!="greyfen" or site.get("interaction_id")!=STATION: return false
	cast=site.get_node_or_null(PLACE) as Node3D
	if cast==null or not cast.is_visible_in_tree(): return false
	bera=cast.get_node_or_null("StreetSweeper") as MeshInstance3D
	if bera==null or bera.mesh==null or bera.mesh.get_blend_shape_count()==0: return false
	var settings: Node=game.input_router.settings_manager
	still=settings!=null and bool(settings.settings.get("reduced_motion",false))
	baker = Baker.borrow(game,cast)
	shot.axis=cast.global_basis*Vector3(-.52,0,.85)
	if still:
		shot.subject="node:LooseHeel"
		shot.axis=_heel_axis()
		shot.distance=.97
		shot.elevation_degrees=11.
		shot.seconds=3.1
		shot.caption="Bera lifts her heel. The sole hangs open. “Ventilation.”"
		if is_instance_valid(baker):
			shot.subject = "node:RollAndLooseHeel"
			shot.axis = baker.packet.global_basis*Vector3(.10,0,.99)
			shot.distance = 1.83
			shot.elevation_degrees = 8.
			shot.seconds = 5.2
			shot.caption = "Bera lifts her loose heel. “Ventilation.” Nessa looks for string as she slips a small roll into Bera’s bundle."
	return true

func followup_shots() -> Array:
	if still: return []
	var closer := AtTheSeam.new()
	closer.visit=self
	var extra: Array = [{"site_arrangement":closer,"subject":"node:LooseHeel","framing":"insert","include_player":false,
		"target_height":0.,"distance":.84,"elevation_degrees":12.,"axis":_heel_axis(),"seconds":2.25,
		"caption":"A flap opens at the sole. “Ventilation.”"}]
	if is_instance_valid(baker):
		var last := AtTheBoard.new()
		last.visit = self
		var look := baker.shot()
		look.site_arrangement = last
		extra.append(look)
	return extra

func _heel_axis() -> Vector3:
	var edge: Vector3=bera.mesh.get_meta("toe")-bera.mesh.get_meta("loose_heel")
	var outward := edge.slide(Vector3.UP).normalized().cross(Vector3.UP)
	var foot: Vector3=bera.mesh.get_meta("loose_heel")
	if outward.dot(foot.slide(Vector3.UP))<0.: outward=-outward
	return (bera.global_basis*outward).slide(Vector3.UP).normalized()

func dress(stage: Node3D) -> void:
	if not is_instance_valid(bera): return
	if still:
		_mark(stage,"LooseHeel",bera.mesh.get_meta("loose_heel"))
		if is_instance_valid(baker):
			baker.hold_at_the_parcel(stage,bera.to_global(bera.mesh.get_meta("loose_heel")))
		bera.set_blend_shape_value(0,1.)
		stage.tree_exiting.connect(_lower,CONNECT_ONE_SHOT)
	else:
		if is_instance_valid(baker): baker.follow(stage)
		_mark(stage,"StreetSweeperAtBreakfast",Vector3(bera.mesh.get_meta("eyes"))-Vector3.UP*.17)

func _mark(stage: Node3D, id: String, where: Vector3) -> void:
	var aim := Marker3D.new()
	aim.name=id
	stage.add_child(aim)
	aim.global_position=bera.to_global(where)

func _lower() -> void:
	if is_instance_valid(bera): bera.set_blend_shape_value(0,0.)

class AtTheSeam extends RefCounted:
	var visit: RefCounted
	func dress(stage: Node3D) -> void:
		if not is_instance_valid(visit.bera): return
		if is_instance_valid(visit.baker): visit.baker.follow(stage)
		visit._mark(stage,"LooseHeel",visit.bera.mesh.get_meta("loose_heel"))
		var lift := stage.create_tween()
		lift.tween_interval(.12)
		lift.tween_method(_hinge,0.,1.,.60).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		lift.tween_interval(.86)
		lift.tween_method(_hinge,1.,0.,.51).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		stage.tree_exiting.connect(visit._lower,CONNECT_ONE_SHOT)
	func _hinge(phase: float) -> void:
		if is_instance_valid(visit.bera): visit.bera.set_blend_shape_value(0,phase)

class AtTheBoard extends RefCounted:
	var visit: RefCounted
	func dress(stage: Node3D) -> void:
		if is_instance_valid(visit.baker) and not visit.baker.finished:
			visit.baker.dress(stage)
			return
		if not is_instance_valid(visit.cast): return
		var roll := visit.cast.get_node_or_null("BreadForTheHouse/NessasLittleRoll") as MeshInstance3D
		if roll != null and roll.mesh != null:
			var point := Marker3D.new()
			point.name = "NessasExtraRoll"
			stage.add_child(point)
			point.global_position = roll.to_global(roll.mesh.get_meta("center"))
