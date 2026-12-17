extends "res://scripts/interactable.gd"
const Game = preload("res://scripts/models/greyfen_table_games.gd")
const Shapes = preload("res://scripts/immutable_collision_shapes.gd")
const INK := Color("463225")
var wash: bool
var key: String
var pieces: Array[MeshInstance3D] = []
var keepsake: Node3D
var turn := 0
var water_discs:Array[MeshInstance3D]=[]

func place(host: Node, house: Node3D, west: bool) -> void:
	wash = west
	key = "greyfen_bed_water" if wash else "greyfen_grain_ferry"
	setup(key,"village_place","Play Two Beds" if wash else "Play Nessa’s Ferry")
	state_label = "Play"
	position = Vector3(0,0,1.06)
	house.add_child(self)
	build_collision(1.7)
	host._connect_interactable(self)
	var bench := StaticBody3D.new()
	add_child(bench)
	var solid := CollisionShape3D.new()
	solid.shape = Shapes.box(Vector3(1.68,0.86,0.74))
	solid.position.y = 0.43
	bench.add_child(solid)
	host._add_visual_box_child(self,"Table",Vector3(0,0.80,0),Vector3(1.68,0.12,0.74),Color("88572e"))
	for x in [-0.71,0.71]:
		for z in [-0.25,0.25]:
			host._add_visual_box_child(self,"Leg",Vector3(x,0.4,z),Vector3(0.10,0.8,0.10),INK)
	# The washed cloth or sealed parcel stays after the first win, even in replay.
	keepsake = host._add_visual_box_child(self,"Ready",Vector3(0.64,0.915,0.04),Vector3(0.29,0.10,0.36),Color("ede2bc") if wash else Color("be8940"))
	if wash:
		for i in 3:
			# The offline pots share this radius and centre. The washroom
			# shows the saved fill at the meniscus as well as the front scale.
			var x:=-.52+i*.38
			var r:=.15-i*.025
			var water:=CylinderMesh.new()
			water.radial_segments=14
			water.rings=1
			water.top_radius=r
			water.bottom_radius=r
			water.height=.004
			var disc:=MeshInstance3D.new()
			disc.mesh=water
			disc.position=Vector3(x,.87,0)
			disc.material_override=host._mat(Color("628988"))
			add_child(disc)
			water_discs.append(disc)
			var level:MeshInstance3D=host._add_visual_box_child(self,"Measure",Vector3(x,.865,-r-.004),Vector3(.023,.01,.008),Color("92cac1"))
			pieces.append(level)
	else:
		host._add_visual_box_child(self,"River",Vector3(-0.14,0.868,0),Vector3(0.28,0.014,0.70),Color("436879"))
		for i in 4:
			var token: MeshInstance3D = host._add_visual_box_child(self,"Counter",Vector3(0,0.93,i*0.16-0.24),Vector3(0.09,0.14,0.09),[Color("ca5740"),INK,Color("eae1cc"),Color("d1a443")][i])
			token.rotation_degrees.y = 45.0
			pieces.append(token)
	project(host.story_state)

func project(state: Node) -> void:
	var board := Game.position(wash,state.get_flag(key))
	keepsake.visible = bool(state.get_flag(key+"_kept",false))
	for i in pieces.size():
		if wash:
			var height := maxf(0.006, float(board[i])/int(Game.SIZES[i])*(0.15 + 0.026*int(Game.SIZES[i])))
			pieces[i].scale.y = height
			pieces[i].position.y = 0.86 + height/2
			var amount:=float(board[i])/int(Game.SIZES[i])
			water_discs[i].visible=amount>.001
			water_discs[i].position.y=.861+lerpf(.14,.943,amount)*(.15+.026*int(Game.SIZES[i]))
			var width:=lerpf(.551,.827,smoothstep(.0,.57,amount))
			water_discs[i].scale=Vector3(width,1.,width)
		else:
			pieces[i].position.x = 0.23 if board[i] else -0.53

func play(game: Node, warning: String = "") -> void:
	var board := Game.position(wash,game.story_state.get_flag(key))
	var title := "Two Beds" if wash else "Nessa’s Ferry"
	var actions: Array = []
	turn += 1
	for option in Game.moves(wash,board):
		actions.append({"type":"greyfen_table_move","site":get_instance_id(),"turn":turn,"index":actions.size(),"record_in_history":false,"label":option.label})
	actions.append({"type":"close","label":"Leave the table","record_in_history":false})
	var words := Game.describe(wash,board)
	if not warning.is_empty(): words = warning + "\n" + words
	game.get_tree().paused = true
	game.audio.set_game_paused(true)
	game.hud.show_dialogue({"name":title,"pages":[{"speaker":title,"speaker_id":"narrator","text":words}],"actions":actions})

func move_piece(game: Node, action: Dictionary) -> void:
	if turn != int(action.turn) or not game.zone_root.is_ancestor_of(self) or game.player.global_position.distance_to(global_position)>3.5:
		game._resume_game()
		return
	var board := Game.position(wash,game.story_state.get_flag(key))
	var options := Game.moves(wash,board)
	var index := int(action.index)
	if index < 0 or index >= options.size():
		game._resume_game()
		return
	var option := options[index]
	var warning := str(option.get("warning",""))
	if warning == "":
		game.story_state.set_flag(key,option.next)
		if Game.solved(wash,option.next):
			game.story_state.set_flag(key+"_kept",true)
		project(game.story_state)
		game.story_save_pending = true
		game.call_deferred("_persist_story_action")
	play(game,warning)
