extends Node3D
## After the fighting: one ordinary bird beside the road, never on Bram's cart.
const ART := "res://assets/characters/wychwood_hunters/roadside_crow.scn"
const QUEST := "main_road_of_crows"
enum Moment { WAITING, ARRIVING, LISTENING, CALLING, PERCHED, LEAVING }

var game: Node
var zone: Node3D
var stone_model := Transform3D.IDENTITY
var stones: MeshInstance3D
var bird: Node3D
var body: Node3D
var head: Node3D
var bill: Node3D
var throat: Node3D
var feet: Node3D
var wings: Array[Node3D] = []
var plumage: Array[MeshInstance3D] = []
var landing := Transform3D.IDENTITY
var state := Moment.WAITING
var time := 0.
var quiet := 0.
var next_sample := 0.
var sounded := false
var still := false

static func install(context: ZoneBuildContext, surface: MeshInstance3D, model: Transform3D) -> void:
	if context.get_story_flag("novel_edition", 0) != 1: return
	var visitor := new()
	visitor.name = "CrowAtTheRoadsideStone"
	visitor.zone = context.zone_root
	visitor.game = context.construction_host().coordinator
	visitor.stones = surface
	visitor.stone_model = model
	surface.add_child(visitor)
	visitor.set_process(false)
	context.story_state.changed.connect(visitor._after_the_encounter)
	visitor.landing = surface.global_transform*model
	visitor._after_the_encounter()

func _after_the_encounter() -> void:
	if not is_instance_valid(game) or is_processing(): return
	if not bool(game.story_state.get_flag("wychwood_pack_cleared",false)) and not game.quests.is_objective_done(QUEST,"fight_ghoulkin") and not game.quests.is_completed(QUEST): return
	set_process(true)

func _process(delta: float) -> void:
	if not is_instance_valid(game) or game.zone_root != zone or game.current_zone_id != "wychwood" or game.zone_transition_pending or not game.game_started: return
	var player := game.player as CharacterBody3D
	if player == null or not player.can_control or not game.input_router.is_gameplay_context(): return
	var settings: Node = game.input_router.settings_manager
	still = settings != null and bool(settings.settings.get("reduced_motion",false))
	if state in [Moment.WAITING, Moment.LISTENING, Moment.PERCHED]:
		next_sample += delta
		if next_sample < .18: return
		delta = minf(next_sample,.28)
		next_sample = 0.
		var seat := landing.origin
		var distance := player.global_position.distance_to(seat)
		if distance > 12. or game._story_has_active_combat():
			quiet = 0.
			return
		if state==Moment.WAITING:
			# Let the end-of-fight feedback and Kael's own breath finish.
			# If his boots are already on the stone, keep it empty for him.
			if distance<2.1: quiet=0.; return
			quiet += delta
			if quiet>=3.75 and _mount():
				state = Moment.LISTENING if still else Moment.ARRIVING
				time = 0.
				_pose(0.,0.,0.,0.)
				if state==Moment.ARRIVING: _arrival(0.)
			return
		if distance<1.40 and not still:
			state = Moment.LEAVING
			time = 0.
			return
		if state==Moment.LISTENING:
			time += delta
			if time>=.8:
				time=0.
				state=Moment.CALLING
		elif not still:
			var look := bird.to_local(player.global_position)
			var yaw := clampf(atan2(look.x,look.z),-.53,.53)
			head.rotation.y = lerp_angle(head.rotation.y,yaw,.31)
		return
	time += delta
	match state:
		Moment.ARRIVING:
			if still or time>=1.26:
				bird.global_transform=landing
				_pose(0.,0.,0.,0.)
				state=Moment.LISTENING
				time=0.
			else: _arrival(time/1.26)
		Moment.CALLING:
			if game._story_has_active_combat():
				_pose(0.,0.,0.,0.)
				state=Moment.PERCHED if sounded else Moment.LISTENING
				time=0.
				return
			var call := smoothstep(.14,.27,time)*(1.-smoothstep(.41,.66,time))
			_pose(0.,0.,call,0.)
			if not sounded and time>=.25:
				sounded=true
				# Existing quiet location-aware recording; it emits no enemy cue.
				game.audio.play_spatial_event("village_crow",bill.to_global(Vector3(0,0,.090)),player.global_position,19.,0.,0.)
			if time>=1.06:
				_pose(0.,0.,0.,0.)
				state=Moment.PERCHED
		Moment.LEAVING:
			if still or time>=1.10: queue_free(); return
			var t := time/1.10
			var move := smoothstep(0.,1.,t)
			bird.global_position = landing.origin + Vector3(4.2*move,2.1*sin(t*PI*.54),-1.8*move)
			var away := Vector3(4.2,0.,-1.8).normalized()
			var axis := Basis.looking_at(-away,Vector3.UP)
			bird.global_basis = landing.basis.slerp(axis,smoothstep(.0,.36,t))
			_pose(smoothstep(0.,.21,t),sin(t*TAU*2.3),0.,smoothstep(.03,.24,t))

func _arrival(t: float) -> void:
	var left := 1.-smoothstep(0.,1.,t)
	# Arrive from the outside of the clearing, clear of the central road.
	bird.global_position = landing.origin+Vector3(2.75*left,1.36*left+.18*sin(PI*t),-1.3*left)
	var opened := 1.-smoothstep(.63,.98,t)
	var flare := smoothstep(.38,.64,t)*(1.-smoothstep(.68,.99,t))
	_pose(opened,sin(t*TAU*2.15)*(1.-.68*flare),0.,1.-smoothstep(.49,.81,t),flare)

func _pose(spread: float, stroke: float, caw: float, tucked: float, flare := 0.) -> void:
	for i in wings.size():
		var side := -1. if i==0 else 1.
		var open := Basis.IDENTITY
		if i < plumage.size() and plumage[i].get_blend_shape_count() == 2:
			plumage[i].set_blend_shape_value(0, spread)
			plumage[i].set_blend_shape_value(1, spread*clampf(.48+.48*stroke-.4*flare,0.,1.))
			open = Basis(Vector3.RIGHT,-.34*flare)
		else:
			open = Basis(Vector3.UP,-side*1.37*spread)
		var flap := Basis(Vector3.BACK,side*(.28+.60*stroke)*spread)
		wings[i].basis = flap*open
	feet.position.y = .046*tucked
	feet.rotation.x = .35*tucked
	body.rotation.x = -.095*spread-.15*flare-.055*caw if not still else 0.
	head.rotation.x = -.21*caw if not still else 0.
	bill.rotation.x = .31*caw if not still else (.14 if caw>.18 else 0.)
	throat.scale = Vector3(1.+.15*caw,1.+.12*caw,1.+.22*caw) if not still else Vector3.ONE

func _mount() -> bool:
	if bird != null: return true
	if not ResourceLoader.exists(ART,"PackedScene"): return false
	var packed := load(ART) as PackedScene
	if packed==null: return false
	bird = packed.instantiate() as Node3D
	var perch: Transform3D = bird.get_meta("perch")
	landing = (stones.global_transform*stone_model*perch).orthonormalized()
	add_child(bird)
	bird.global_transform = landing
	body = bird.get_node("Body")
	head = body.get_node("Head")
	bill = head.get_node("LowerBill")
	throat = head.get_node("Throat")
	feet = bird.get_node("Feet")
	wings.assign([body.get_node("WingR"),body.get_node("WingL")])
	for wing in wings: plumage.append(wing.get_node("FoldedFlightFeathers"))
	return true
