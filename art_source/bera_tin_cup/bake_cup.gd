extends SceneTree
## An empty, hand-raised tin cup for Bera's older grandchild. It is made
## at passenger-pose scale; the child instance sizes it with the hand.

const OUT := "res://assets/characters/bera_tin_cup.res"
const SIDES := 48
# From the underside up the outside, over the rolled lip and down to the
# inside floor. The top stays open when sighted from above on the ferry.
const PROFILE := [
	[-.060,.002],[-.060,.047],[-.059,.050],[-.056,.052],[-.052,.0515],
	[-.044,.051],[-.035,.053],[.022,.0615],[.065,.0685],[.068,.0693],
	[.069,.0710],[.071,.0716],[.073,.0704],[.073,.0686],[.071,.0674],
	[.068,.0678],[.020,.060],[-.043,.0495],[-.054,.047],[-.055,.002],
]

func _initialize() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in PROFILE.size():
		var row: Array = PROFILE[i]
		var prev: Array = PROFILE[maxi(0,i-1)]
		var next: Array = PROFILE[mini(i+1,PROFILE.size()-1)]
		for j in SIDES:
			var a := TAU*j/SIDES
			var dent := .0009*cos(3.0*a+.35)+.00065*sin(5.0*a+float(row[0])*9.0)
			var radius := float(row[1]) + dent*smoothstep(.002,.040,float(row[1]))
			var p := Vector3(cos(a)*radius, float(row[0]), sin(a)*radius)
			var normal := Vector3(cos(a)*(float(next[0])-float(prev[0])),
					float(prev[1])-float(next[1]), sin(a)*(float(next[0])-float(prev[0]))).normalized()
			var tone := Color("#93958d").lerp(Color("#b3b4a6"), .30+.17*cos(a*3.0)+.08*sin(a*5.0))
			if i >= 14: tone = tone.darkened(.14)
			if i in [3,10,11,12,13]: tone = tone.lightened(.15)
			if j == 32 and i in range(5,10): tone = tone.darkened(.17)
			surface.set_color(tone)
			surface.set_normal(normal)
			surface.add_vertex(p)
	for i in PROFILE.size()-1:
		for j in SIDES:
			var a := i*SIDES+j
			var b := i*SIDES+(j+1)%SIDES
			for index in [a,b,a+SIDES,b,b+SIDES,a+SIDES]:
				surface.add_index(index)
	for k in range(1,SIDES-1):
		var final_ring := (PROFILE.size()-1)*SIDES
		for index in [0,k+1,k,final_ring,final_ring+k,final_ring+k+1]:
			surface.add_index(index)
	var tin := StandardMaterial3D.new()
	tin.vertex_color_use_as_albedo = true
	tin.vertex_color_is_srgb = true
	tin.roughness = .45
	tin.metallic = .56
	surface.set_material(tin)
	var cup := surface.commit()
	cup.resource_name = "The grandchild's empty tin cup"
	var result := ResourceSaver.save(cup,OUT,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Baked Bera's family tin cup: ", error_string(result))
	quit(result)
