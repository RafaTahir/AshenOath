extends RefCounted

const Layout = preload("res://scripts/hud_layout_policy.gd")
const MARKS := {"singe":"NessaOvenCuff","mend":"NessaBlueMend"}

static func bind_pages(topic: Dictionary, game: Node) -> void:
	for page: Dictionary in topic.get("pages",[]):
		var mark: String=MARKS.get(page.get("beat",""),"")
		if not mark.is_empty(): page.dialogue_insert=_compose.bind(weakref(game),mark)

static func _compose(rig: Node, actor: Node3D, owner: WeakRef, name: String) -> Dictionary:
	var game:=owner.get_ref() as Node
	if game==null or game.current_zone_id!="greyfen" or actor.get("interaction_id")!="saga_nessa" or not actor.is_visible_in_tree(): return {}
	var focus:=actor.find_child(name,true,false) as Node3D
	var driver:=actor.find_child("CharacterAnimationDriver",true,false)
	if focus==null or not focus.is_visible_in_tree() or driver==null or not driver.is_valid(): return {}
	var policy: Dictionary=game.hud.state._layout_policy
	if policy.is_empty(): return {}
	var size: Vector2=policy.canvas_size
	var safe: Rect2=policy.safe_rect
	var panel: Rect2=Layout.dialogue_layout(policy,false,1,4).frame
	var room:=panel.position.y-safe.position.y
	if size.x<1. or size.y<1. or room<size.y*.14: return {}
	var point:=focus.global_position
	var forward: Vector3=driver.get_visible_forward().slide(Vector3.UP).normalized()
	var side:=(point-actor.global_position).slide(Vector3.UP).normalized()
	if side.is_zero_approx(): return {}
	var distance:=.58*maxf(1.,.83*size.y/size.x)
	var screen_y:=(safe.position.y+room*.50)/size.y
	for front_mix: float in [.46,.10,.82]:
		var eye:=point+(side+forward*front_mix+Vector3.UP*.24).normalized()*distance
		var player_xz:=Vector2(game.player.global_position.x,game.player.global_position.z)
		var nearest:=Geometry2D.get_closest_point_to_segment(player_xz,Vector2(point.x,point.z),Vector2(eye.x,eye.z))
		if player_xz.distance_squared_to(nearest)<.082: continue
		var view:=(point-eye).normalized()
		var up:=view.cross(Vector3.UP).normalized().cross(view)
		var aim:=point-up*(1.-2.*screen_y)*distance*tan(deg_to_rad(20.))
		var placed: Vector3=rig._collide_camera(aim,eye)
		if placed.distance_squared_to(eye)<.004: return {"look":aim,"eye":placed,"fov":40.,"subject_id":focus.get_instance_id()}
	return {}
