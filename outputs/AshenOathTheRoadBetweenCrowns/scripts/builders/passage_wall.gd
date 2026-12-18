extends RefCounted

## The castle has a walled passage instead of a steep solid wedge of earth.
## Use the exact mitres of the road edge along its dogleg. The terminus
## remains open, and the rear face does not leave a visible triangular cut.
static func build(edge:PackedVector3Array,back:PackedVector3Array) -> ArrayMesh:
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var height:=Vector3.UP*4.5
	var station:=0.
	for i in edge.size()-1:
		var a:=edge[i]
		var b:=edge[i+1]
		var c:=back[i+1]
		var d:=back[i]
		var next:=station+a.distance_to(b)
		var outside:=(d-a+c-b).normalized()
		_quad(surface,[a,b,b+height,a+height],-outside,station,next,4.5)
		_quad(surface,[d,c,c+height,d+height],outside,station,next,4.5)
		_quad(surface,[a+height,b+height,c+height,d+height],Vector3.UP,station,next,.85)
		if i==0:_quad(surface,[a,d,d+height,a+height],a-b,0.,a.distance_to(d),4.5)
		if i==edge.size()-2:_quad(surface,[b,c,c+height,b+height],b-a,0.,b.distance_to(c),4.5)
		station=next
	return surface.commit()

static func _quad(surface: SurfaceTool, p: Array[Vector3], out: Vector3, start:float,end:float,span:float) -> void:
	var n:=(p[1]-p[0]).cross(p[2]-p[0]).normalized()
	var flip:=n.dot(out)>0.
	var uv:=[Vector2(start,span),Vector2(end,span),Vector2(end,0.),Vector2(start,0.)]
	for i in ([0,2,1,0,3,2] if flip else [0,1,2,0,2,3]):
		surface.set_normal(n if flip else -n)
		surface.set_uv(uv[i])
		surface.add_vertex(p[i])
