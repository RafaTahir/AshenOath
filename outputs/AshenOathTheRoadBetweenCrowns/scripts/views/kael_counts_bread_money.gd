extends Node3D

const Grip = preload("res://scripts/views/novel/elna_bell_grip.gd")
const IK = preload("res://scripts/views/character_arm_ik.gd")
const SkinPoint = preload("res://scripts/views/kael_wipes_his_brow.gd").SkinPoint
const Fit = preload("res://scripts/views/kaels_bread_money_contacts.gd")
const Presence = preload("res://scripts/character_presence.gd")
const COPPER := "res://assets/narrative_props/wychwood/brams_little_purse_little_coin.res"
const PIECES := [Vector2(-.009,.001),Vector2(.009,.002),Vector2(-.011,.017),
	Vector2(.009,.019),Vector2(-.010,-.016),Vector2(.010,-.015)]
const COUNT_BEAT := .245

var host: Node
var baker: Node3D
var player: CharacterBody3D
var grip: Grip
var palm := SkinPoint.new()
var fingers := SkinPoint.new()
var thumb := SkinPoint.new()
var coins: MultiMeshInstance3D
var coin_height := 0.
var cash := 0
var elapsed := 0.
var duration := 0.
var still := false
var retired := false
var face: Node
var watched_point := Vector3.INF
var watched_player := false
var looked := false

static func at_counter(game: Node, counter: Node3D, nessa: Node3D) -> void:
	var old := counter.get_node_or_null("BreadMoney")
	if old != null:
		old.retire()
		old.name = "PreviousBreadMoney"
	var sale := new()
	sale.name = "BreadMoney"
	sale.host = game
	sale.baker = nessa
	sale.player = game.player
	sale.process_mode = Node.PROCESS_MODE_PAUSABLE
	counter.add_child(sale)
	game.inventory_operation_completed.connect(sale._receipt)

func _receipt(result: Dictionary) -> void:
	if retired or grip != null or host.hud.preparation_screen_key() != "vendor:nessa_kitchen": return
	if result.get("ok",false) and result.get("operation","") == "buy" and result.get("item_id","") == "travel_bread":
		cash = mini(PIECES.size(),cash+int(result.get("spent",{}).get("coin",0)))

func _physics_process(delta: float) -> void:
	# The counter is paused while the shop owns input. Only present the
	# coppers once the completed purchases are back in the physical scene.
	if retired: return
	if cash == 0 or not _at_work():
		retire()
		return
	if grip == null:
		if not _begin(): retire()
		return
	elapsed += delta
	if elapsed >= duration: retire()

func _at_work() -> bool:
	if not is_instance_valid(player) or not is_instance_valid(baker) or not baker.is_visible_in_tree(): return false
	if host.current_zone_id != "greyfen" or not host.input_router.is_gameplay_context() or host.zone_transition_pending or host.zone_load_request_pending: return false
	if not player.can_control or player.transition_locked or player.health_component.dead or not player.is_on_floor(): return false
	if player._uses_first_person_camera() or player._camera_close_view or player.companion_gesture_time > 0. or player.dodge_time > 0. or player.hurt_react_time > 0.: return false
	if player.get_real_velocity().slide(Vector3.UP).length_squared() > .09 or host.input_router.movement_vector().length_squared() > .01: return false
	if not is_instance_valid(player.animation_driver) or player.animation_driver.has_active_action() or player.animation_driver.story_dialogue_active: return false
	if player.equipment_loadout.is_transitioning() or not player.sword_sheathed or player.bow_aiming or player.field_tool_aiming or player.is_blocking(): return false
	if player.has_node("NovelBurden") or player.has_node("StoryWorkBundle") or player.beam_cast_state != "": return false
	return player.global_position.distance_squared_to(global_position) < 9. and not host._story_has_active_combat()

func _begin() -> bool:
	if not Grip.free_left(player) or not ResourceLoader.exists(COPPER,"ArrayMesh"): return false
	var hand := Grip.prepare(player,true) as Grip
	if hand == null: return false
	var body := player.find_child("P01_MotionFittedAssembly",true,false) as MeshInstance3D
	var slots := {}
	for i in body.skin.get_bind_count(): slots[body.skin.get_bind_name(i)] = i
	for pair: Array in [[palm,Fit.PALM],[fingers,Fit.FINGERS],[thumb,Fit.THUMB]]:
		var corners := []
		for row: Array in pair[1]:
			if not slots.has(row[0]):
				hand.free()
				return false
			corners.append({"point":row[1],"normal":row[2],"joints":PackedInt32Array([slots[row[0]]]),
				"weights":PackedFloat32Array([row[3]])})
		if not pair[0].bind(corners,body.skin,hand.rig):
			hand.free()
			return false
	var copper := load(COPPER) as ArrayMesh
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = copper
	group.instance_count = cash
	coin_height = copper.get_aabb().end.y
	coins = MultiMeshInstance3D.new()
	coins.multimesh = group
	coins.layers = body.layers
	coins.hide()
	add_child(coins)
	var settings: Node = host.input_router.settings_manager
	still = settings != null and bool(settings.settings.get("reduced_motion",false))
	duration = 1.12+cash*COUNT_BEAT
	grip = hand
	hand.update_contact = _count
	hand.rig.add_child(hand)
	return true

func _count(hand: Grip) -> void:
	if retired or not is_instance_valid(coins): return
	var rig := hand.rig
	var right := hand.across()
	var front := hand.front()
	if right.is_zero_approx() or front.is_zero_approx(): return
	var raised := 1. if still else smoothstep(0.,.38,elapsed)*(1.-smoothstep(duration-.36,duration,elapsed))
	var shoulder := IK.world(rig,hand.right.upper)
	var goal := shoulder+front*.26-right*.145-Vector3.UP*.30
	var exposed := palm.locate(rig)
	var along := fingers.locate(rig).origin-exposed.origin
	_place_pad(hand,hand.right,exposed,along,goal,front-right*.33,Vector3.UP+front*.12,raised)
	exposed = palm.locate(rig)
	var up := exposed.basis.z.normalized()
	var forward := (fingers.locate(rig).origin-exposed.origin).slide(up).normalized()
	if forward.is_zero_approx(): return
	var chart := Transform3D(Basis(up.cross(forward),up,forward),exposed.origin)
	coins.global_transform = chart
	var beat := float(cash)-.45 if still else clampf((elapsed-.42)/COUNT_BEAT,0.,cash-.001)
	var index := mini(int(beat),cash-1)
	var fraction := beat-floorf(beat)
	var current := Vector3.ZERO
	for i in cash:
		var nudge := smoothstep(.28,.77,clampf(beat-i,0.,1.))
		var spread: Vector2 = PIECES[i] if cash > 1 else Vector2.ZERO
		var offset := Vector3(spread.x,.0004,spread.y+.0034*nudge)
		coins.multimesh.set_instance_transform(i,Transform3D(Basis(Vector3.UP,i*1.39),offset))
		if i == index: current = chart*offset
	coins.visible = raised > .24
	var tap := 1. if still else smoothstep(.03,.39,fraction)*(1.-smoothstep(.69,.99,fraction))
	var thumb_surface := thumb.locate(rig)
	var left_wrist := rig.global_transform*rig.get_bone_global_pose(hand.left.hand)
	var left_fingers := left_wrist.basis*Vector3(hand.left.frame.y)
	var landing := current+up*(coin_height+.0005+.010*(1.-tap))
	var reach := raised if still else raised*smoothstep(.12,.45,elapsed)
	_place_pad(hand,hand.left,thumb_surface,left_fingers,landing,right*.85+front*.35,-up,reach)
	if coins.visible and elapsed > .32 and not looked: _baker_looks(current)

func _place_pad(hand: Grip, arm: Dictionary, surface: Transform3D, along: Vector3, point: Vector3,
		toward: Vector3, normal: Vector3, amount: float) -> void:
	if amount <= .001: return
	var current := hand.rig.global_transform*hand.rig.get_bone_global_pose(arm.hand)
	var wrist := current.basis.orthonormalized()
	var up := surface.basis.z.normalized()
	var forward := along.slide(up).normalized()
	var next_up := normal.normalized()
	var next_forward := toward.slide(next_up).normalized()
	if forward.is_zero_approx() or next_forward.is_zero_approx(): return
	var patch := Basis(forward.cross(up),forward,up)
	var desired := Basis(next_forward.cross(next_up),next_forward,next_up)*patch.transposed()*wrist
	var mixed := wrist.slerp(desired.orthonormalized(),amount)
	var offset := wrist.transposed()*(surface.origin-current.origin)
	var wrist_goal := surface.origin.lerp(point,amount)-mixed*offset
	IK.solve(hand.rig,arm,wrist_goal,hand.across(),mixed,hand.across()*float(arm.side)*.61+Vector3.DOWN*.79,1.)

func _baker_looks(at: Vector3) -> void:
	looked = true
	if baker.global_position.distance_squared_to(at)>12.25 or Presence.has_protected_owner(baker): return
	var observer := baker.find_child("CharacterFaceDriver",true,false)
	if not is_instance_valid(observer) or observer.terminal_dead or observer.conversation_active: return
	if observer.attention_mode != "auto" and not (observer.attention_mode == "actor" and observer.focus_target == player): return
	watched_player = observer.attention_mode == "actor"
	if observer.set_focus_point(at):
		face = observer
		watched_point = at

func retire() -> void:
	if retired: return
	retired = true
	hide()
	set_physics_process(false)
	if is_instance_valid(grip): grip.retire()
	if is_instance_valid(face) and face.attention_mode == "point" and face.focus_point.is_equal_approx(watched_point):
		face.set_focus_target(player if watched_player and is_instance_valid(player) else null)
	queue_free()

func _exit_tree() -> void:
	if not retired: retire()
