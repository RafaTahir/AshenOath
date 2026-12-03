extends RefCounted
## A remembered payment on the original shrine worktop. The road contract and
## the player's purse retain their normal owners throughout the optional look.
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const Cast = preload("res://scripts/story_cast_profile.gd")
const SCENE := "res://assets/narrative_props/greyfen/anwens_four_silver.tscn"
const ACTION := "remember_anwens_four_silver"
const ROAD := "main_road_of_crows"
const TITLE := "Four silver for the north road"
const WORDS := "Anwen counts four silver onto the table from separate little bags. One has a label in a school hand. Kael leaves it unread."
const SECONDS := 6.15
const COINS := [^"SilverOne",^"SilverTwo",^"SilverThree",^"SilverFour"]

var site: Node3D
var hand: MeshInstance3D
var coins: Array[MeshInstance3D] = []
var mouths: PackedVector3Array
var upright := Basis.IDENTITY
var reduced := false

static func _table(game: Node, keeper: Node3D) -> Node3D:
	if not is_instance_valid(game) or game.current_zone_id != "greyfen" or not is_instance_valid(game.zone_root) or not is_instance_valid(game.player): return null
	if not is_instance_valid(keeper) or keeper.is_queued_for_deletion() or not keeper.is_visible_in_tree(): return null
	if Cast.registered_actor(game.zone_root,"sister_anwen") != keeper: return null
	if not game.quests.is_objective_done(ROAD,"speak_anwen") and not game.quests.is_completed(ROAD): return null
	var table := game.zone_root.get_node_or_null("AnwenCareTable") as Node3D
	if table == null or not table.is_visible_in_tree() or table.is_queued_for_deletion() or table.has_node("AnwensFourSilver"): return null
	if keeper.global_position.distance_to(game.player.global_position)>3.1 or keeper.global_position.distance_to(table.global_position)>3.9: return null
	return table

static func invite(game: Node, keeper: Node3D, content: Dictionary) -> void:
	if _table(game,keeper) == null or not ResourceLoader.exists(SCENE,"PackedScene"): return
	content.get_or_add("actions",[]).append({"type":ACTION,"label":"Remember the four silver","source":keeper.get_instance_id(),"record_in_history":false})

static func choose(game: Node, action: Dictionary) -> void:
	var id := int(action.get("source",0))
	var keeper := instance_from_id(id) as Node3D if id>0 else null
	game._resume_game()
	if is_instance_valid(keeper):
		_remember.call_deferred(game,weakref(keeper))

static func _remember(game: Node, source: WeakRef) -> void:
	var keeper := source.get_ref() as Node3D
	var table := _table(game,keeper)
	if table==null or not game.input_router.is_gameplay_context() or game.get_tree().paused or game._story_has_active_combat(): return
	var layer: Node=game.zone_root.get_node_or_null("StoryActivities/NovelScenes")
	if layer != null and (not layer.pending.is_empty() or layer.get_node_or_null("CinematicDirection")!=null): return
	if layer==null: layer=table
	var packed := load(SCENE) as PackedScene
	if packed==null: return
	var take := new()
	take.site=packed.instantiate() as Node3D
	if take.site==null: return
	# This right/front part of the retained 1.21 m table stays clear of the
	# returned freight ledger and Bram's own purse toward its middle.
	take.site.position=Vector3(.265,1.016,.205)
	take.site.hide()
	table.add_child(take.site)
	var shot := {"subject":"part:Count","interior_eye":^"Eye","framing":"insert","target_height":0.,
		"include_player":false,"site_arrangement":take,"seconds":SECONDS,"caption":WORDS}
	if not Director.play_landmark_sequence(layer,game,"anwens_four_silver",0,take.site,[shot],TITLE):
		take._remove()
		if game.input_router.is_gameplay_context() and not game._story_has_active_combat():
			game.hud.toast("Anwen counted four silver from separate little bags. Kael left the label unread.",5.)

func bind_site(game: Node, actual: Node3D, _shot: Dictionary) -> bool:
	if site!=actual: return false
	hand=site.get_node("Hand") as MeshInstance3D
	var palette := site.get_meta("hand_palette") as ArrayMesh
	var finish := palette.surface_find_by_name("Anwen Hand") if palette!=null else -1
	if finish<0 or palette.surface_get_material(finish)==null: return false
	hand.set_surface_override_material(0,palette.surface_get_material(finish))
	var face: Vector3=hand.mesh.get_meta("coin_face")
	var down:=Vector3.DOWN.slide(face).normalized()
	upright=Basis(face.cross(down).normalized(),face,down)
	var bags := site.get_node("Bags") as MeshInstance3D
	mouths=bags.mesh.get_meta("mouths")
	for path: NodePath in COINS:
		coins.append(site.get_node(path) as MeshInstance3D)
	var keeper := Cast.registered_actor(game.zone_root,"sister_anwen")
	if not _frame(game,keeper): return false
	var settings: Node=game.input_router.settings_manager
	reduced=settings!=null and bool(settings.settings.get("reduced_motion",false))
	return true

func _frame(game: Node, keeper: Node3D) -> bool:
	var focus := site.get_node("Count") as Marker3D
	var lens := site.get_node("Eye") as Marker3D
	var size: Vector2=game.get_viewport().get_visible_rect().size
	var aspect:=size.x/maxf(1.,size.y)
	var half_vertical:=maxf(tan(deg_to_rad(25.)),tan(deg_to_rad(15.))/maxf(.1,aspect))
	var distance:=maxf(.35,.185/(half_vertical*maxf(.1,aspect)))
	for axis: Vector3 in [Vector3(-.25,.83,.53),Vector3(.16,.88,.46),Vector3(-.52,.84,.16)]:
		var eye:=focus.global_position+site.global_basis*axis.normalized()*distance
		var a:=Vector2(eye.x,eye.z)
		var b:=Vector2(focus.global_position.x,focus.global_position.z)
		var person:=Vector2(keeper.global_position.x,keeper.global_position.z)
		if Geometry2D.get_closest_point_to_segment(person,a,b).distance_to(person)<.24: continue
		var ray:=PhysicsRayQueryParameters3D.create(eye,focus.global_position,1|(1<<6))
		if not site.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): continue
		lens.global_position=eye
		return true
	return false

func dress(stage: Node3D) -> void:
	stage.tree_exiting.connect(_remove,CONNECT_ONE_SHOT)
	site.show()
	_pose(4. if reduced else 0.)
	if not reduced:
		var tempo:=stage.create_tween()
		tempo.tween_method(_pose,0.,4.,SECONDS-.25)

func _remove() -> void:
	if is_instance_valid(site):
		site.hide()
		site.queue_free()

func _edge(i: int) -> Vector3:
	return Vector3(mouths[i].x*.73,0.,.071+.005*cos(1.8*i))

func _seated(i: int, lay: float) -> Transform3D:
	var radius:=float(coins[i].mesh.get_meta("radius"))
	var half_height:=float(coins[i].mesh.get_meta("half_thickness"))
	var axis:=upright.y.cross(Vector3.UP).normalized()
	var tilt:=Basis(axis,upright.y.angle_to(Vector3.UP)*lay)
	var pose:=tilt*upright
	# The same point on the bottom rim supports the coin from the
	# upright placement through its fall. Its upper face ends horizontal.
	var center:=_edge(i)-pose.z*radius
	center.y+=half_height*absf(pose.y.y)
	return Transform3D(pose,center)

func _start(i: int) -> Vector3:
	return mouths[i]+Vector3(0.,-.010,0.)

func _pose(turns: float) -> void:
	if not is_instance_valid(site): return
	var i:=mini(3,floori(turns))
	var t:=clampf(turns-float(i),0.,1.)
	var pad_offset:=upright.z*.0065
	var pickup:=_start(i)
	var release_at:=_seated(i,0.).origin-pad_offset
	var previous:=mouths[0]+Vector3(-.030,.052,-.016) if i==0 else _seated(i-1,0.).origin-pad_offset+Vector3(-.008,.040,-.014)
	var clear:=release_at+Vector3(-.008,.040,-.014)
	var pinch:=pickup
	var open:=0.
	if t<.22:
		var arrive:=smoothstep(0.,.22,t)
		pinch=previous.lerp(pickup,arrive)+Vector3.UP*.025*sin(PI*arrive)
		open=1.-smoothstep(.14,.24,t)
	elif t<.72:
		var across:=smoothstep(.24,.72,t)
		# Lift free of the cloth mouth before bringing the silver forward.
		var up:=smoothstep(.22,.36,t)*(1.-smoothstep(.58,.72,t))
		pinch=pickup.lerp(release_at,across)+Vector3.UP*.047*up
		open=1.-smoothstep(.14,.24,t)
	else:
		open=smoothstep(.73,.82,t)
		pinch=release_at.lerp(clear,smoothstep(.81,1.,t))
	hand.position=pinch
	hand.set_blend_shape_value(0,open)
	for j in coins.size():
		if j<i:
			coins[j].transform=_seated(j,1.)
		elif j>i or t<.22:
			coins[j].transform=Transform3D(upright,_start(j)+pad_offset)
		elif t<=.72:
			coins[j].transform=Transform3D(upright,pinch+pad_offset)
		else:
			coins[j].transform=_seated(j,smoothstep(.755,.865,t))
		coins[j].basis=coins[j].basis*Basis(Vector3.UP,.63*j-.27)
