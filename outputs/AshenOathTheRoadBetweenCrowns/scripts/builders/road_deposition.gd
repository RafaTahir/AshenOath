extends RefCounted
## Wet limestone, drag marks and fallen alder. Preserve 1:1 sample locations
## from the authored road. No opaque boxes, collision or per-decal materials.
var vertices:=PackedVector3Array()
var colours:=PackedColorArray()
var triangles:=PackedInt32Array()

func _ring(pos:Vector3, size:Vector3, paint:Color, angle:float, angular:int, cut:float) -> void:
	var start:=vertices.size()
	var turn:=Basis(Vector3.UP, angle)
	vertices.append(pos)
	colours.append(paint)
	for k:float in [0.60,1.0]:
		for i in angular:
			var a:=i*TAU/angular
			var r:=k*.5*(.95+.14*sin(pos.x*6.+pos.z+3.*a)+.14*cos(a*5.-2.6*pos.z))
			var t:=Vector3(r*sin(a)*size.x,0.,r*cos(a)*size.z)
			vertices.append(pos+turn*t)
			colours.append(Color(paint,paint.a*(cut if k>=1. else .85)))
	for i in angular:
		var j:=start+1+i
		var n:=start+1+(i+1)%angular
		triangles.append_array(PackedInt32Array([start,n,j,j,n,n+angular,n+angular,j+angular,j]))

func sheen(pos:Vector3,size:Vector3) -> void:
	_ring(pos,size,Color(.20,.19,.17,.28),pos.z*.76,16,0.)

func stain(pos:Vector3,paint:Color) -> void:
	for i in 3:
		var angle:=2.399*i+pos.x
		var p:=pos+Vector3(.34*cos(angle),.0006*i,.165*sin(angle))
		_ring(p,Vector3(.72-.128*i,.0,.33),paint,angle,13,0.)

func scatter(pos:Vector3,size:Vector3) -> void:
	for i in 4:
		var a:=pos.z*4.1+i*2.42
		var t:=pos+Vector3(size.x*cos(a)*.52,.0015*i,size.z*sin(a)*.81)
		var edge:=Vector3(.034+.015*cos(a),0.,.107+.04*sin(a))
		_ring(t,edge,Color(.40+.13*sin(a),.22+.10*cos(a),.083,.91),a,7,.72)

func wheel_lane(frame:Transform3D,size:Vector3) -> void:
	# Follow the measured cart gauge. The two wheels share the axle drift.
	var along_x:=size.x>size.z
	var length:=maxf(size.x,size.z)
	var width:=minf(size.x,size.z)
	var path_start:=vertices.size()
	for i in 25:
		var t:=float(i)/24.
		var drift:=.081*sin(6.*t+.6)+.046*sin(14.*t)
		var variation:=.72+.14*cos(27.*t)+.13*sin(t*44.+frame.origin.z)
		for edge:float in [-.69,-.34,.34,.69]:
			var distance:=length*(t-.5)
			var track:=drift+width*edge*variation
			var offset:=Vector3(distance,0.,track) if along_x else Vector3(track,0.,distance)
			var p:=frame*offset
			p.y=.049
			vertices.append(p)
			var fade:=smoothstep(0.,.095,minf(t,1.-t))
			colours.append(Color(.212,.157,.097,(.674*variation*fade) if absf(edge)<.47 else .0))
		if i==0:continue
		for j in 3:
			var n:=path_start+(i-1)*4+j
			triangles.append_array(PackedInt32Array([n,n+1,n+4,n+4,n+1,n+5]))

func tracks(size:Vector3,paint:Color) -> void:
	for i in 3:
		var zone:=Vector3((i-1)*size.x*.31,.002*i,(i-1)*size.z*.083)
		_ring(zone,Vector3(size.x*(.32+.11*i),0.,size.z*(.65+.17*i)),Color(paint.lightened(.10),.78),.034*sin(i*4.6),23,0.)

func finish(parent:Node3D, label_name:String, roughness:float) -> MeshInstance3D:
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_COLOR]=colours
	data[Mesh.ARRAY_INDEX]=triangles
	var up:=PackedVector3Array()
	up.resize(vertices.size())
	up.fill(Vector3.UP)
	data[Mesh.ARRAY_NORMAL]=up
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var material:=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.roughness=roughness
	material.metallic_specular=.24
	material.render_priority=-2
	mesh.surface_set_material(0,material)
	var layer:=MeshInstance3D.new()
	layer.name=label_name
	layer.mesh=mesh
	layer.visibility_range_end=32.
	layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(layer)
	return layer
