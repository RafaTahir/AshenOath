extends "res://scripts/interactable.gd"
## One threshold owns the door, its obstruction, and the saved latch.
const Shapes = preload("res://scripts/immutable_collision_shapes.gd")
const HOMES := ["Flour store", "Washroom", "Provision room", "Pell's kitchen"]
const WOOD := Color("613c24")
const BAND := Color("312f29")
var home: int
var latch: String
var planks: Node3D
var bolt: CollisionShape3D

static func block(body: StaticBody3D, center: Vector3, size: Vector3) -> CollisionShape3D:
	var box := CollisionShape3D.new()
	box.shape = Shapes.box(size)
	box.position = center
	body.add_child(box)
	return box

static func notice(parent: Node3D) -> void:
	var board := StaticBody3D.new()
	board.name = "NoticeBoardSolid"
	parent.add_child(board)
	block(board, Vector3(0,1.25,0), Vector3(1.55,0.90,0.12))
	for side in [-0.55,0.55]:
		block(board, Vector3(side,0.7,0), Vector3(0.16,1.4,0.16))

func furnish(host: Node, root: Node3D, body: StaticBody3D, variant: int) -> void:
	home = variant
	latch = "greyfen_open_%d" % home
	var accessible := home in [1,2]
	setup("greyfen_threshold_%d" % home,"village_place",("Open " if accessible else "Knock at ") + str(HOMES[home]))
	state_label = "Open" if accessible else "Knock"
	position = Vector3(0,0,-1.86)
	root.add_child(self)
	build_collision(1.45)
	host._connect_interactable(self)
	if not accessible:
		block(body,Vector3(0,1.18,0),Vector3(4.32,2.48,3.60))
		# Stop just outside the projecting door on the two occupied houses.
		var jamb := StaticBody3D.new()
		add_child(jamb)
		block(jamb,Vector3(0,1,0),Vector3(1.04,2,0.18))
		return
	for side in [-1.0,1.0]:
		block(body, Vector3(side*2.12,1.18,0),Vector3(0.28,2.56,3.62))
		block(body, Vector3(side*1.45,1.18,-1.70),Vector3(1.58,2.56,0.32))
	block(body, Vector3(0,1.18,1.70),Vector3(4.4,2.56,0.30))
	block(body, Vector3(0,2.26,-1.70),Vector3(1.32,0.38,0.32))
	# Only the two enterable homes get these fittings. The private doors
	# retain their knock interaction and original solid wall.
	var finish:=preload("res://scripts/builders/weathered_frame.gd")
	var quality:=str(host.settings.settings.get("quality_preset","balanced"))
	finish.place(root,host.world_materials,quality,"workroom",Vector3.ZERO,{},13.)
	if home==1:
		finish.place(root,host.world_materials,quality,"beds_pots",Vector3(0,0,1.06),{},13.)
	var table := preload("res://scripts/builders/greyfen_worktable.gd").new()
	table.place(host,root,home == 1)
	var leaf := StaticBody3D.new()
	leaf.name = "PocketDoor"
	add_child(leaf)
	bolt = block(leaf,Vector3(0,1.03,0.20),Vector3(1.34,2.06,0.13))
	planks = Node3D.new()
	leaf.add_child(planks)
	for i in 8:
		host._add_visual_box_child(planks,"Plank",Vector3((i-3.5)*0.169,1.03,0.20),Vector3(0.167,2.06,0.095),WOOD.lightened((i*5%7)*0.009))
	for y in [0.32,1.73]:
		host._add_visual_box_child(planks,"Batten",Vector3(0,y,0.20),Vector3(1.35,0.105,0.14),BAND)
	host._add_visual_box_child(planks,"BrassPull",Vector3(-0.47,0.98,0.20),Vector3(0.045,0.25,0.19),Color("bd8b42"))
	if bool(host.story_state.get_flag(latch,false)):
		_release()

func use_home(game: Node) -> void:
	if home not in [1,2]:
		game.hud.toast("The miller's shutter rattles. Try the store window." if home == 0 else "A kettle sings behind the door. Give Pell some privacy.")
		return
	if not interaction_enabled: return
	set_interaction_enabled(false)
	game.story_state.set_flag(latch,true)
	game.hud.toast("A measure puzzle waits at the wash table." if home == 1 else "Nessa’s ferry game is on the back table.")
	game.story_save_pending = true
	game.call_deferred("_persist_story_action")
	if game.hud.reduced_motion:
		_release()
	else:
		var motion := create_tween()
		motion.tween_property(planks,"position:x",1.36,0.32).set_trans(Tween.TRANS_SINE)
		motion.tween_callback(_release)

func _release() -> void:
	# Stored completely inside the jamb. No closing sweep can catch a walker.
	set_interaction_enabled(false)
	planks.hide()
	bolt.set_deferred("disabled",true)
