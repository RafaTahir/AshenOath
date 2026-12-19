extends RefCounted
## Capture the actual game camera at the live actor locations without
## sending a dialogue event, resolving a battle or changing a checkpoint.
## Subjects behind event gates are explicitly labelled stand-ins
## from the matching prepared scene, only on this isolated profile.

const PLAN:={
	"greyfen":"C01 C02 C03 C04 C05 C06 C11 C12 M15",
	"wychwood":"M01 M02 M03 M11 M19 M20",
	"deep_wood":"M06 M14",
	"old_mill":"M07 M09 M10",
	"burned_farmstead":"M13",
	"marsh_crossing":"M18",
	"bandit_road":"C07",
	"vargan_court":"C10",
	"record_hall":"C08 C09 M16",
	"undercroft":"M04 M05 M12",
	"hart_glade":"M08 M17"
}
const STAGED:={"M02":Vector3(-1.9,.055,-6.75),"M19":Vector3(1.42,.055,-5.72),"M20":Vector3(-.82,.055,-5.99),"M03": Vector3(-.6,.04,-5.8),"M06":Vector3(.8,.04,-5.),
	"M07":Vector3(.8,.04,-6.3),"M05":Vector3(0.,.04,1.)}

var viewer
var game
var rig
var hero:Node3D
var pool:Dictionary

func photograph(district:SceneTree, zone:String) -> Dictionary:
	viewer=district
	game=viewer.game
	rig=game.camera_rig
	hero=game.player
	var source:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	for entry:Dictionary in source.values():
		pool[String(entry.source).get_file().left(3)]=entry
	var original:=hero.global_transform
	var base:Vector3=Vector3(rig.yaw,rig.pitch,rig.distance)
	var roster:Dictionary={}
	var visited:Dictionary={}
	for subject:Node3D in game.zone_root.find_children("*","Node3D",true,false):
		if not subject.has_meta("prepared_actor_source"):continue
		var code:=String(subject.get_meta("prepared_actor_source")).get_file().left(3)
		if not roster.has(code) or not roster[code].is_visible_in_tree():roster[code]=subject
	var keys:String=PLAN.get(zone,"")
	if "neighbours" in viewer.options:keys=" ".join(roster.keys())
	for code:String in keys.split(" ",false):
		if "select" in viewer.options and not code in viewer.options:continue
		var subject:Node3D=roster.get(code)
		var stand:=false
		if is_instance_valid(subject) and not subject.is_visible_in_tree():
			viewer.note(["hidden",zone,code,subject.get_path()])
		if code in STAGED and (not is_instance_valid(subject) or not subject.is_visible_in_tree()):
			subject=_stage(code)
			stand=true
		if not is_instance_valid(subject):
			push_error("No subject "+code+" at "+zone)
			continue
		var point:=subject.global_position
		var spoke:=_heading(subject)
		if stand and zone=="wychwood":
			subject.rotation.y+=1.11
			spoke=_heading(subject)
		if code=="M05" and stand:spoke=spoke.rotated(Vector3.UP,PI-.4)
		if code=="M09":spoke=Vector3(.87,0.,-.49).normalized()
		var actor:Node3D=subject
		var human:=code.begins_with("C")
		if subject.get_parent() is Area3D:actor=subject.get_parent()
		var choice:=_view(point,spoke,code)
		hero.global_position=choice.origin
		hero.global_basis=choice.basis
		hero.reset_physics_interpolation()
		hero.velocity=Vector3.ZERO
		await viewer.frames(3)
		if viewer.paused:push_error("Unexpected interruption during "+code);break
		viewer.paused=true
		var to_hero:=hero.global_position-subject.global_position
		rig.distance=3.44 if human else 4.73
		rig.yaw=atan2(to_hero.x,to_hero.z)+.08
		rig.pitch=-.095 if human else -.15
		rig._dialogue_exit.clear()
		rig.prepare_view()
		await viewer.frames(2)
		var tag:=zone+"_"+code
		var light:bool=subject.is_visible_in_tree()
		viewer.note(["sit",code,subject.get_path(),stand,light,subject.global_position,spoke,hero.global_position])
		visited[code]={"staged":stand,"shown":light,"path":str(subject.get_path())}
		await viewer.shot(tag+"_walk")
		var direction=load("res://scripts/dialogue_runtime_coordinator.gd").new()
		if human:
			game._set_interactable_label_visible(actor,false)
			direction.stage(actor,hero,rig,Callable())
			await viewer.create_timer(1.07,true).timeout
			direction.refresh_page(hero,rig,{"speaker_id":str(actor.name),"performance":{"framing":"authored_close"}},game.settings)
		else:
			rig.frame_story_action(subject)
			viewer.note(["size",code,rig._dialogue_actor_bounds(subject),rig._dialogue_focus])
		await viewer.create_timer(.79,true).timeout
		await viewer.shot(tag+"_portrait")
		if code=="C01":
			await viewer.create_timer(.31,true).timeout
			direction.refresh_page(hero,rig,{"speaker_id":"kael","performance":{"framing":"authored_close"}},game.settings)
			await viewer.create_timer(.79,true).timeout
			await viewer.shot(zone+"_P01_portrait")
			visited.P01={"staged":false,"shown":true,"path":str(hero.get_path())}
		if human:
			var face_pose:=subject.find_child("CharacterLifePose",true,false)
			viewer.note(["framing",code,rig._dialogue_focus,face_pose.get("seat_shift") if face_pose else null])
			direction.release(hero)
		else:rig.release_dialogue_frame()
		viewer.paused=false
		if stand:subject.queue_free()
	hero.global_transform=original
	hero.reset_physics_interpolation()
	rig.yaw=base.x
	rig.pitch=base.y
	rig.distance=base.z
	rig.prepare_view()
	return visited

func _heading(actor:Node3D) -> Vector3:
	var rig_nodes:=actor.find_children("*","Skeleton3D",true,false)
	if rig_nodes.size()>0:
		var face:Skeleton3D=rig_nodes[0]
		var left:=face.find_bone("Face_Eye_L")
		var right:=face.find_bone("Face_Eye_R")
		var pivot:=face.find_bone("Head")
		if left>=0 and right>=0 and pivot>=0:
			var eye:=face.get_bone_global_pose(left).origin.lerp(face.get_bone_global_pose(right).origin,.5)
			var f:=face.global_basis*(eye-face.get_bone_global_pose(pivot).origin)
			f.y=0.
			if f.length()>.005:return f.normalized()
	var outward:=actor.global_basis.z if actor.get_meta("source_forward_positive_z",false) else -actor.global_basis.z
	outward.y=0.
	return outward.normalized()

func _view(point:Vector3,axis:Vector3,code:String) -> Transform3D:
	var distance:float={"M06":4.22,"M07":5.12,"M05":4.05,"M08":4.22,"M03":3.56}.get(code,2.07 if code.begins_with("C") else 2.86)
	point.y=maxf(0.,point.y)
	var world:=hero.get_world_3d().direct_space_state
	var out:=Transform3D.IDENTITY
	var best:=-1.e6
	for degrees:float in [0.,-18.,22.,-38.,42.,-61.,63.,-91.,97.,145.,180.]:
		var front:=axis.rotated(Vector3.UP,deg_to_rad(degrees))
		var p:=point+distance*front
		var below:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.68,p-Vector3.UP*1.6,1)
		below.exclude=[hero.get_rid()]
		var hit:=world.intersect_ray(below)
		if not hit.is_empty():p.y=hit.position.y
		var dest:=p+front*(3.6 if code.begins_with("C") else 4.6)+Vector3.UP*2.31
		var view:=PhysicsRayQueryParameters3D.create(point+front*.73+Vector3.UP*1.27,dest,1 | (1<<6))
		view.exclude=[hero.get_rid()]
		var block:=world.intersect_ray(view)
		var score:=1.-absf(degrees)*.002
		if not block.is_empty():score-=1.55*block.position.distance_to(dest)/distance
		if hit.is_empty() or absf(p.y)>.54:score-=.7
		if score>best:
			best=score
			out=Transform3D(Basis.looking_at(-front),p+Vector3.UP*.034)
		if best>.99:break
	return out

func _stage(code:String) -> Node3D:
	var item:Dictionary=pool[code]
	var actor:Node3D=load(item.path).instantiate()
	actor.name="ReviewOnly"+code
	var coat:=load("res://scripts/views/monster_material_view.gd") as Script
	if not coat.prepare(actor,item.source):
		push_error(item.source)
	load("res://scripts/views/grounded_fit.gd").attach(actor,item.source)
	game.zone_root.add_child(actor)
	actor.global_position=STAGED[code]
	actor.rotation.y=PI
	actor.set_meta("source_forward_positive_z",true)
	var driver:Node=load("res://scripts/character_animation_driver.gd").new()
	driver.name="CharacterAnimationDriver"
	actor.add_child(driver)
	if not driver.configure(actor,{"idle":"Idle","walk":"Walking","run":"Running","attack":"Attack","hit":"HitReact","death":"Death"}):push_error("Cannot stage "+code)
	return actor
