extends RefCounted
## Author-time groom for the Wychwood carter. Coordinates below follow the
## Villager_Male_Atlas lip, jaw and sideburn in its metre-space bind mesh.
## The face hit, including its skin weights, comes from the final body bake.

const ROOTS_ACROSS := 68
const ROOTS_DOWN := 10
const ARC := 1.275
# Angle, hairline, turn of the jaw. Keep the mouth and the back of the neck clear.
const JAW := [
	Vector3(0,1.613,1.588), Vector3(.21,1.6115,1.592),
	Vector3(.39,1.617,1.597), Vector3(.56,1.628,1.605),
	Vector3(.82,1.644,1.618), Vector3(1.04,1.660,1.635),
	Vector3(1.19,1.677,1.650), Vector3(ARC,1.680,1.674),
]
const PEPPER := Color("#4a433b")
const ASH := Color("#a19a89")
const SILVER := Color("#c0b9a6")
const SILT := Color("#4c4130")
const CLAY := Color("#746047")

var triangles: Array[PackedVector3Array] = []
var ground_roots := PackedVector3Array()
var right: Vector3
var up: Vector3
var front: Vector3
var scale_to_body: float
var low_side: float
var breakfast := false

static func bake_into(body: ArrayMesh, source: Array, final_points: PackedVector3Array, clean_breakfast := false) -> void:
	var groom = new()
	groom.breakfast = clean_breakfast
	if not groom._fit(source,final_points):
		push_error("Unable to locate Bram's jaw on the posed Villager_Male_Atlas surface")
		return
	groom._sculpt(body)

func _fit(source: Array, final_points: PackedVector3Array) -> bool:
	var p: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	for start in range(0,indices.size(),3):
		var i := indices[start]
		var j := indices[start+1]
		var k := indices[start+2]
		var first := p[i]
		var second := p[j]
		var third := p[k]
		if minf(first.y,minf(second.y,third.y)) > 1.714 or maxf(first.y,maxf(second.y,third.y)) < 1.57: continue
		if maxf(absf(first.x),maxf(absf(second.x),absf(third.x))) > .134: continue
		triangles.append(PackedVector3Array([first,second-first,third-first,
			final_points[i],final_points[j]-final_points[i],final_points[k]-final_points[i]]))
	# Head axes are measured in the centred Death01 mesh. They include the
	# character's final lean, twist and export scale, without posing any bone.
	var left := _contact(-.76,1.664)
	var other := _contact(.76,1.664)
	var bridge := _contact(.012,1.681)
	var chin := _contact(.012,1.589)
	if left.is_empty() or other.is_empty() or bridge.is_empty() or chin.is_empty(): return false
	right = left[1].direction_to(other[1])
	scale_to_body = left[1].distance_to(other[1]) / left[0].distance_to(other[0])
	# Remove the nose/chin depth difference in bind space before deriving the
	# tilted vertical from the forehead and chin. Four facial hits supply a
	# rest/pose frame independent of the imported skeleton's bone axes.
	var bind_x := left[0].direction_to(other[0])
	var bind_y := (bridge[0]-chin[0]).slide(bind_x).normalized()
	var posed_y := (bridge[1]-chin[1]).slide(right).normalized()
	var rotation := Basis(right,posed_y,right.cross(posed_y)) * Basis(bind_x,bind_y,bind_x.cross(bind_y)).transposed()
	up = (rotation*Vector3.UP).normalized()
	front = (rotation*Vector3.BACK).normalized()
	low_side = -1.0 if left[1].y <= other[1].y else 1.0
	for row in ROOTS_DOWN+1:
		for col in ROOTS_ACROSS+1:
			var angle := ARC*(2.*col/ROOTS_ACROSS-1.)
			var limits := _jaw_height(absf(angle))
			var y := lerpf(limits.x,limits.y,float(row)/ROOTS_DOWN)
			var contact := _contact(angle,y)
			if contact.is_empty(): return false
			ground_roots.append(contact[1])
	return true

func _contact(angle: float, y: float) -> PackedVector3Array:
	# Tiny offsets handle the duplicated centre/UV seam of the atlas. Keep the
	# original triangle barycentrics to follow the same skin as the posed head.
	for correction: Vector2 in [Vector2(0,0),Vector2(.0027,0),Vector2(-.0031,.00035),Vector2(.005,-.00060)]:
		var ray := Vector3(sin(angle+correction.x),0,cos(angle+correction.x))
		var origin := Vector3(0,y+correction.y,-.027)
		var nearest_front := -1.
		var hit := PackedVector3Array()
		for tri in triangles:
			var across := ray.cross(tri[2])
			var determinant := tri[1].dot(across)
			if absf(determinant) < .0000000001: continue
			var offset := origin-tri[0]
			var a := offset.dot(across)/determinant
			if a < -.000005 or a > 1.000005: continue
			var side := offset.cross(tri[1])
			var b := ray.dot(side)/determinant
			if b < -.000005 or a+b > 1.000005: continue
			var depth := tri[2].dot(side)/determinant
			if depth < .019 or depth <= nearest_front: continue
			nearest_front = depth
			hit = PackedVector3Array([origin+ray*depth,tri[3]+tri[4]*a+tri[5]*b])
		if not hit.is_empty(): return hit
	return PackedVector3Array()

func _jaw_height(angle: float) -> Vector2:
	for i in range(1,JAW.size()):
		var a: Vector3 = JAW[i-1]
		var b: Vector3 = JAW[i]
		if angle <= b.x:
			return Vector2(a.y,a.z).lerp(Vector2(b.y,b.z),inverse_lerp(a.x,b.x,angle))
	var last: Vector3 = JAW.back()
	return Vector2(last.y,last.z)

func _root(u: float, v: float) -> Vector3:
	var x := clampf((u+1.)*.5,0.,1.)*ROOTS_ACROSS
	var y := clampf(v,0.,1.)*ROOTS_DOWN
	var col := mini(floori(x),ROOTS_ACROSS-1)
	var row := mini(floori(y),ROOTS_DOWN-1)
	var i := row*(ROOTS_ACROSS+1)+col
	var above := ground_roots[i].lerp(ground_roots[i+1],x-col)
	i += ROOTS_ACROSS+1
	return above.lerp(ground_roots[i].lerp(ground_roots[i+1],x-col),y-row)

func _outward(u: float) -> Vector3:
	return front*cos(u*ARC)+right*sin(u*ARC)

func _hair(u: float, t: float, lift: float = 0.) -> Vector3:
	var grown := smoothstep(.52,1.,t)
	var sideburn := 1.-smoothstep(.82,1.,absf(u))
	var fan := .30+.70*(1.-pow(absf(u),1.55))
	var ridge := .5+.5*cos(63.*u+1.42*sin(7.*u+4.*t)-3.1*t)
	var depth := .0007 + sideburn*(.006+.005*ridge)*sin(clampf(t,0.,1.)*PI*.82)
	# Short close cheek growth, heavier chin, then a turn under the jaw.
	# Loose ends settle a few millimetres under world gravity on the low cheek.
	var point := _root(u,minf(1.,t/.77))
	point += (_outward(u)*(depth+lift) - up*grown*fan*(.044+.0045*sin(34.*u))
		- front*grown*grown*.012*fan)*scale_to_body
	point.y -= .007*grown*(.55+.45*u*low_side)
	point.y = maxf(.0018,point.y)
	return point

func _salt(u: float, t: float) -> Color:
	var grey := (.21+.48*(1.-smoothstep(.22,.92,absf(u)))+.12*t)
	grey += .09*cos(42.*u-2.*t)+.07*sin(86.*u+2.*t)
	var result := PEPPER.lerp(ASH,clampf(grey,.08,.88))
	if breakfast: return result
	var ground := smoothstep(.20,.91,u*low_side)*smoothstep(.34,1.,t)
	return result.lerp(SILT,.69*ground)

func _sculpt(body: ArrayMesh) -> void:
	var hair := SurfaceTool.new()
	hair.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := PackedVector3Array()
	var old_colors := PackedColorArray()
	for row in 20:
		var t := row/19.
		var line := PackedVector3Array()
		var colors := PackedColorArray()
		for col in ROOTS_ACROSS+1:
			var u := -1.+2.*col/ROOTS_ACROSS
			line.append(_hair(u,t))
			colors.append(_salt(u,t).darkened(.15))
		if row > 0: _join(hair,last,line,old_colors,colors)
		last=line
		old_colors=colors
	# Close the hanging chin underneath, so the lifted cheek reads from both
	# sides of the broken shaft. The edge returns to the actual jaw surface.
	var underside := PackedVector3Array()
	for i in last.size():
		var u := -1.+2.*i/ROOTS_ACROSS
		underside.append(_root(u,.91)-_outward(u)*.002)
	_join(hair,last,underside,old_colors,old_colors)
	var rng := RandomNumberGenerator.new()
	rng.seed = 210594
	for layer in 2:
		for i in 67:
			var u := -.977+(i+rng.randf_range(-.22,.22))*1.951/66.
			var start := rng.randf_range(-.016,.19) if layer == 0 else rng.randf_range(.29,.57)
			var end := rng.randf_range(.61,.92) if layer == 0 else rng.randf_range(.93,1.025)
			var grey_tip := rng.randf_range(.06,.34)*(1.-.62*absf(u))
			_lock(hair,u,start,end,rng.randf_range(.009,.022),rng.randf_range(-.027,.027),grey_tip)
	for sign_side: float in [-1.,1.]:
		_lip(hair,sign_side)
	_finish(hair,body,"Bram — salt and pepper chin",.90)
	if breakfast:
		_breakfast_crumbs(body)
		return
	var earth := SurfaceTool.new()
	earth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 47:
		var u := low_side*rng.randf_range(-.36,.84)
		var t := rng.randf_range(.49,.97)
		_silt(earth,u,t,rng.randf_range(.019,.045),rng.randf_range(.031,.073),rng.randf_range(.0012,.0029))
	_finish(earth,body,"Bram — silt caught in the lower beard",.94)

func _breakfast_crumbs(body: ArrayMesh) -> void:
	# Irregular little shards sit between the original locks. A couple of
	# split golden edges distinguish crust from the softer pale crumb.
	var crumbs := SurfaceTool.new()
	crumbs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 32017
	for site: Vector3 in [Vector3(-.28,.35,.0026), Vector3(-.22,.48,.0014),
			Vector3(-.41,.55,.0022), Vector3(.11,.39,.0017), Vector3(.35,.32,.0029),
			Vector3(.39,.62,.0015), Vector3(.16,.70,.0018)]:
		var normal := _outward(site.x)
		var centre := _hair(site.x, site.y, .0010)
		var tangent := up.cross(normal).normalized()
		var apex := centre + normal * site.z * .90 + up * site.z * .22
		var rim := PackedVector3Array()
		var beige := Color("#d8b985").lerp(Color("#b4854c"),rng.randf_range(.04,.55))
		var count := 5
		for j in count:
			var angle := TAU * j / count + rng.randf_range(-.18,.18)
			var r := site.z * rng.randf_range(.67,1.23)
			rim.append(centre + tangent * cos(angle) * r + up * sin(angle) * r * .84)
		for j in count:
			var k := (j + 1) % count
			_triangle(crumbs, apex, rim[j], rim[k], beige.lightened(.12),
				beige.darkened(.05 + .11 * (j % 3)), beige.darkened(.13))
	_finish(crumbs,body,"Bram — breakfast crumbs in the grey beard",.97)

func _lock(tool: SurfaceTool, u: float, start: float, end: float, width: float, curl: float, silver: float) -> void:
	var last := PackedVector3Array()
	var old_colors := PackedColorArray()
	for j in 8:
		var v := j/7.
		var t := lerpf(start,end,v)
		var mid := u+curl*sin(v*PI*.79)-u*.029*v*v
		var w := width*(.025+.975*pow(maxf(0.,sin(v*PI)),.67))
		var tint := _salt(mid,t).lerp(SILVER,silver*(.26+.74*v))
		var colors := PackedColorArray([tint.darkened(.12),tint,tint.darkened(.16)])
		var ring := PackedVector3Array([_hair(mid-w,t,.0004),_hair(mid,t,.0006+.0020*w/width),_hair(mid+w,t,.0004)])
		if j > 0: _join(tool,last,ring,old_colors,colors)
		last=ring
		old_colors=colors

func _lip(tool: SurfaceTool, side: float) -> void:
	# Two short tapered wings leave the central philtrum and the lip line visible.
	var last := PackedVector3Array()
	var old_colors := PackedColorArray()
	for j in 23:
		var t := j/22.
		var pos := _contact(side*lerpf(.05,.39,t),1.6415-.014*pow(t,1.45))
		if pos.is_empty(): return
		var radial := _outward(side*lerpf(.05,.39,t)/ARC)
		var centre := pos[1]+radial*.0027
		var w := (.001+.0038*sin(t*PI)) * scale_to_body
		var ring := PackedVector3Array([centre+up*w,centre+radial*.003,centre-up*w])
		var tint := PEPPER.lerp(ASH,.23+.13*cos(j*1.22))
		var colors := PackedColorArray([tint.darkened(.13),tint,tint.darkened(.12)])
		if side > 0.:
			ring.reverse()
			colors.reverse()
		if j > 0: _join(tool,last,ring,old_colors,colors)
		last=ring
		old_colors=colors

func _silt(tool: SurfaceTool, u: float, t: float, width: float, length: float, thickness: float) -> void:
	# Press short, irregular clots into the existing hairs along their grain.
	var centre := _hair(u,t,thickness+.0014)
	var previous := Vector3.ZERO
	var wet := SILT.lerp(CLAY,.18+.14*cos(18.*u+9.*t))
	for i in 8:
		var a := TAU*i/7.
		var f := .94+.13*sin(3.*a+7.*u)
		var rim := _hair(u+width*cos(a)*f,t+length*sin(a)*f,.0006)
		if i > 0: _triangle(tool,centre,previous,rim,wet,wet,wet.darkened(.12))
		previous = rim

func _join(tool: SurfaceTool, a: PackedVector3Array, b: PackedVector3Array, c: PackedColorArray, d: PackedColorArray) -> void:
	for j in a.size()-1:
		_triangle(tool,a[j],a[j+1],b[j+1],c[j],c[j+1],d[j+1])
		_triangle(tool,a[j],b[j+1],b[j],c[j],d[j+1],d[j])

func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	tool.set_color(ca)
	tool.add_vertex(a)
	tool.set_color(cb)
	tool.add_vertex(b)
	tool.set_color(cc)
	tool.add_vertex(c)

func _finish(tool: SurfaceTool, mesh: ArrayMesh, title: String, roughness: float) -> void:
	tool.generate_normals()
	tool.index()
	tool.commit(mesh)
	var index := mesh.get_surface_count()-1
	mesh.surface_set_name(index,title)
	var material := StandardMaterial3D.new()
	material.resource_name = title
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = roughness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(index,material)
