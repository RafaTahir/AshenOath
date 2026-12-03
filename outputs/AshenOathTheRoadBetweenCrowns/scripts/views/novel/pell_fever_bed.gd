extends RefCounted

const PALLET := "res://assets/narrative_props/greyfen/pell_fever_pallet.scn"
const TOMA := "res://assets/narrative_props/greyfen/toma_beside_pell.scn"
const Wash = preload("res://scripts/views/novel/mira_window_wash.gd")
const Table = preload("res://scripts/builders/novel/tabletop.gd")
const FOCUS := ^"PellSleepingFocus"
const EYE := ^"PellSleepingEye"

var house: Node3D
var site: Node3D
var bedding: PackedScene
var father: MeshInstance3D
var marks: Array[Marker3D] = []
var still := false
var portrait := false

static func passage(state: Node) -> Dictionary:
	if state.get_flag("novel_edition",0) != 1 or Wash.moved(state): return {}
	# The basin can remain available on an older journey that already knows
	# the recovered child. Taking its water still uses the ordinary work.
	if state.get_flag("novel_done_pell_drawing",false) or int(state.get_flag("novel_step_pell_drawing",0)) > 0: return {}
	if state.get_flag("novel_pell_medicine","") == "upper_bed": return {}
	return {"shots":[{"site_arrangement":new(), "subject":"part:" + str(FOCUS), "interior_eye":EYE,
		"framing":"insert", "include_player":false, "target_height":0.0, "seconds":3.6,
		"caption":"Pell sleeps with a fist tucked under her cheek. Her coverlet rises and falls too quickly."}]}

func bind_site(game: Node, source: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "greyfen" or source.get("interaction_id") != Wash.STATION: return false
	if not source.is_visible_in_tree() or source.has_node(FOCUS) or source.has_node(EYE): return false
	house = game.zone_root.get_node_or_null(Wash.HOUSE) as Node3D
	if house == null: return false
	var shell := house.get_node_or_null("AuthoredHouse") as MeshInstance3D
	if shell == null or shell.mesh == null or not shell.is_visible_in_tree(): return false
	var bowl := game.zone_root.get_node_or_null(Wash.DISPLAY + "/Basin/CleanBowl") as MeshInstance3D
	if bowl == null or bowl.mesh == null or not bowl.is_visible_in_tree(): return false
	if not ResourceLoader.exists(PALLET,"PackedScene"): return false
	bedding = load(PALLET) as PackedScene
	if bedding == null: return false
	# The bedside figure belongs to this private view. Leave the living farmer
	# and his normal schedule at the fold, just as before.
	if ResourceLoader.exists(TOMA, "PackedScene"):
		var likeness:=load(TOMA) as PackedScene
		if likeness!=null:
			var staged:=likeness.instantiate()
			var body:=staged as MeshInstance3D
			if body!=null and body.mesh!=null and body.find_blend_shape_by_name("HandStops")>=0 and body.mesh.has_meta("eyes_standing"):
				father=body
				shot.caption="Pell sleeps with her fist under her cheek. Her coverlet rises too quickly. “Let her sleep, Toma,” Mira says. His hand stops above the bed."
			else: staged.free()
	site = source
	var settings: Node = game.input_router.settings_manager
	still = settings != null and bool(settings.settings.get("reduced_motion",false))
	var screen: Vector2 = game.get_viewport().get_visible_rect().size
	portrait = screen.x < screen.y
	return true

func dress(stage: Node3D) -> void:
	var pallet := bedding.instantiate() as Node3D
	stage.add_child(pallet)
	# Behind the west-lane house's working sill. The window, outside bowl,
	# original building and all actors keep their ordinary world ownership.
	pallet.global_transform = house.global_transform * Transform3D(Basis.IDENTITY,Vector3(-.79,.065,.34))
	var focus := pallet.get_node("FaceAndFist") as Marker3D
	var lens := focus.position + Vector3(-.040,.260,.743 if not portrait else .89)
	var look:=focus.position
	if father!=null:
		pallet.add_child(father)
		# Stay on the original window side, inside the house. Her forehead
		# is in the lower half; his stopped hand is between her face and his.
		var eyes: Vector3=father.mesh.get_meta("eyes_standing")
		look=look.lerp(eyes,.48)
		lens=look+Vector3(1.10 if portrait else 1.02,.095,1.25)
	_place_mark(FOCUS,pallet.to_global(look))
	_place_mark(EYE,pallet.to_global(lens))
	_room(pallet)
	stage.tree_exiting.connect(_release_marks,CONNECT_ONE_SHOT)
	house.tree_exiting.connect(Callable(stage.get_parent(),"skip"),CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	var child := pallet.get_node("Pell") as MeshInstance3D
	if still:
		child.set_blend_shape_value(0,.50)
		if father!=null: _father_at(1.72,father,father.get_node_or_null("TomasFace") as MeshInstance3D)
		return
	if father!=null:
		# One unfinished reach, then stillness. No repeated gesture during
		# the player's reading time; these tweens belong to the shot itself.
		var expression := father.get_node_or_null("TomasFace") as MeshInstance3D
		_father_at(0.,father,expression)
		var reach := stage.create_tween()
		reach.tween_method(_father_at.bind(father,expression),0.,2.98,2.98)
	# A single shallow rise is enough to read a breath. Head, eyes, fingers
	# and pillow have zero morph deltas. Holding a finished shot stays quiet.
	var breath := stage.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for rise: float in [.48,.52,.50]:
		breath.tween_method(_breathe.bind(child),0.0,1.0,rise)
		breath.tween_method(_breathe.bind(child),1.0,0.0,.62)

func _father_at(seconds: float, parent: MeshInstance3D, expression: MeshInstance3D) -> void:
	var hand := .5-.5*cos(PI*clampf((seconds-.60)/.92,0.,1.))
	hand -= .16*(.5-.5*cos(PI*clampf((seconds-2.24)/.74,0.,1.)))
	parent.set_blend_shape_value(0,hand)
	if expression == null: return
	# His jaw parts before the reach. The eyes come back to Pell while the
	# lips are still parted; they close before the fingers have stopped.
	# The four normalized weights also keep the seam on his cheek in place.
	var opens := smoothstep(.06,.42,seconds)
	var looks := smoothstep(.46,.75,seconds)
	var closes := smoothstep(.78,1.12,seconds)
	var free := 1.-hand
	expression.set_blend_shape_value(0,hand)
	expression.set_blend_shape_value(1,free*(1.-opens))
	expression.set_blend_shape_value(2,free*opens*(1.-looks))
	expression.set_blend_shape_value(3,free*looks*(1.-closes))

func _breathe(amount: float, child: MeshInstance3D) -> void:
	child.set_blend_shape_value(0,amount)

func _place_mark(path: NodePath, world_position: Vector3) -> void:
	var mark := Marker3D.new()
	mark.name = path.get_name(0)
	mark.top_level = true
	site.add_child(mark)
	mark.global_position = world_position
	marks.append(mark)

func _release_marks() -> void:
	for mark in marks:
		if is_instance_valid(mark):
			if is_instance_valid(mark.get_parent()): mark.get_parent().remove_child(mark)
			mark.queue_free()

func _room(pallet: Node3D) -> void:
	# Interior faces of the closed house. A narrow strip of pale light from
	# the real wash window falls across the linen.
	Table.box(pallet,Vector3(0,-.022,0),Vector3(2.8,.044,2.5),Color("#746754"))
	Table.box(pallet,Vector3(0,.88,-.68),Vector3(2.8,1.76,.05),Color("#8d8270"))
	Table.box(pallet,Vector3(-.80,.87,-.64),Vector3(.065,1.75,.061),Color("#625546"))
	var window := OmniLight3D.new()
	window.name = "WashWindowLight"
	pallet.add_child(window)
	window.position = pallet.to_local(house.to_global(Vector3(-1.42,1.24,1.69)))
	window.light_color = Color("#ffefd9")
	window.light_energy = 1.06
	window.omni_range = 2.85
	window.shadow_enabled = false
