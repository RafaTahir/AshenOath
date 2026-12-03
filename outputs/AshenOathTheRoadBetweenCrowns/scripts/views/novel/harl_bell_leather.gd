extends RefCounted

## Harl's plain doubled leather passes through the forged bail. The strip
## encircles its 3.7-mm section at y=.135, clear of both original peened ears.
const ELNA := Vector3(.012,.186,.001)
const KAEL := Vector3(-.015,.185,.001)
const RIM := Vector3(-.044,.018,.012)
static var strip: ArrayMesh

static func thread_through(bell: Node3D) -> void:
	if strip==null:
		var tool:=SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var knots:=PackedVector3Array([
			Vector3(-.007,.135,-.0055),Vector3(-.009,.149,-.005),
			Vector3(-.019,.173,-.0035),Vector3(-.023,.182,-.001),
			Vector3(-.019,.186,.0002),Vector3(-.005,.187,.0005),
			Vector3(.012,.186,.001),Vector3(.021,.181,.002),
			Vector3(.018,.172,.003),Vector3(.007,.152,.005),
			Vector3(.001,.140,.006),Vector3(-.001,.134,.0055),
			Vector3(-.003,.130,.0028),Vector3(-.005,.130,-.0028),
			Vector3(-.007,.135,-.0055)])
		var rows: Array[PackedVector3Array]=[]
		for i in knots.size():
			var tangent:=(knots[(i+1)%(knots.size()-1)]-knots[posmod(i-1,knots.size()-1)]).normalized()
			# Crown is broad across each fingertip. Flatten the doubled strip
			# into its original slot as it passes under the metal.
			var width_axis:=Vector3.BACK.slide(tangent).normalized()
			if width_axis.is_zero_approx(): width_axis=Vector3.RIGHT
			var thick:=tangent.cross(width_axis).normalized()*.00118
			var across:=width_axis*(.0041+.0013*smoothstep(.143,.181,knots[i].y))
			rows.append(PackedVector3Array([knots[i]-across+thick,knots[i]+across+thick,
				knots[i]+across-thick,knots[i]-across-thick]))
		for i in rows.size()-1:
			for j in 4:
				var k: int=(j+1)%4
				var rubbed:=smoothstep(.165,.186,knots[i].y)
				var tint:=Color("#66523e").lerp(Color("#88705a"),rubbed*.67) if j%2==0 else Color("#554434")
				tool.set_color(tint)
				for point: Vector3 in [rows[i][j],rows[i+1][j],rows[i][k],rows[i][k],rows[i+1][j],rows[i+1][k]]:
					tool.add_vertex(point)
		tool.generate_normals()
		var hide:=StandardMaterial3D.new()
		hide.vertex_color_use_as_albedo=true
		hide.cull_mode=BaseMaterial3D.CULL_DISABLED
		hide.roughness=.88
		strip=tool.commit()
		strip.surface_set_material(0,hide)
	var loop:=MeshInstance3D.new()
	loop.name="WornCartLeather"
	loop.mesh=strip
	bell.add_child(loop)
