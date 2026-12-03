extends Node3D
## Journal and roadside inspection use the figure from the clearing.
const FIGURE := "res://assets/narrative_props/wychwood/sella_with_the_shawl.tscn"
const EARTH := "res://assets_external/textures/runtime/wet_mud_albedo.jpg"

var sella: MeshInstance3D
var lens: Camera3D
var detail := false

static func available(quests: Node) -> bool:
	return is_instance_valid(quests) and (quests.is_completed("main_road_of_crows") or quests.is_objective_done("main_road_of_crows","fight_ghoulkin")) and ResourceLoader.exists(FIGURE,"PackedScene")

static func mount(stage: Node3D, camera: Camera3D):
	if not ResourceLoader.exists(FIGURE,"PackedScene"): return null
	var packed := load(FIGURE) as PackedScene
	if packed==null: return null
	var figure := packed.instantiate() as MeshInstance3D
	if figure==null or figure.mesh==null: return null
	var patch := new()
	patch.lens=camera
	patch.sella=figure
	stage.add_child(patch)
	patch.add_child(figure)
	var earth := PlaneMesh.new()
	earth.size=Vector2(6,6)
	var mud := StandardMaterial3D.new()
	mud.albedo_color=Color("#6f6759")
	mud.roughness=.83
	if ResourceLoader.exists(EARTH,"Texture2D"):
		mud.albedo_texture=load(EARTH)
		mud.uv1_scale=Vector3(3.2,3.2,1.)
	earth.material=mud
	var floor_patch := MeshInstance3D.new()
	floor_patch.mesh=earth
	floor_patch.position.y=-.002
	patch.add_child(floor_patch)
	patch.get_viewport().size_changed.connect(patch.frame)
	return patch

func frame() -> void:
	if not is_visible_in_tree(): return
	var grip: Vector3 = sella.mesh.get_meta("hand_grip")
	var hem: Vector3 = sella.mesh.get_meta("yellow_edge")
	var shoulder: Vector3 = sella.mesh.get_meta("covered_shoulder")
	var point := grip.lerp(hem,.35) if detail else shoulder.lerp(grip,.57)
	var axis := Vector3(.38,.60,.79) if detail else Vector3(.34,.51,.85)
	var distance := .51 if detail else 1.13
	var size := get_viewport().get_visible_rect().size
	lens.keep_aspect=Camera3D.KEEP_WIDTH if size.x<size.y else Camera3D.KEEP_HEIGHT
	lens.look_at_from_position(to_global(point+axis.normalized()*distance),to_global(point),Vector3.UP)
