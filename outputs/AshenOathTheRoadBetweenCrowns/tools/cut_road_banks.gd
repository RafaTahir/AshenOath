extends RefCounted

## Offline only. A decorative horizon authored before the connector atlas
## must fall away below the road. Break crossing triangles exactly on both
## verges. Do not cut the walkable strip, water, gallery props or ritual art.
const WILDS := ["deep_wood","old_mill","burned_farmstead","marsh_crossing","bandit_road"]

static func fit(source:ArrayMesh, zones:Array) -> ArrayMesh:
	var atlas:Script = load("res://scripts/world_sector_manifest.gd")
	var cuts:Array[Rect2]=[]
	for zone:String in zones:
		for road:Dictionary in atlas.connections(zone):
			var points:PackedVector3Array=atlas.connector_points(road)
			for i in range(1,points.size()):
				var a:=Vector2(points[i-1].x,points[i-1].z)
				var b:=Vector2(points[i].x,points[i].z)
				var strip:=Rect2(a,Vector2.ZERO).expand(b).grow(float(road.half_width)+.32)
				if not cuts.has(strip):cuts.append(strip)
	assert(not cuts.is_empty())
	var result:=ArrayMesh.new()
	result.resource_name=source.resource_name
	for key in source.get_meta_list():result.set_meta(key,source.get_meta(key))
	for i in source.get_surface_count():
		var arrays:=source.surface_get_arrays(i)
		if i==0:
			assert(source.surface_get_name(i) in ["","forest_ground"])
			_surface(arrays,cuts).commit(result)
		else:result.add_surface_from_arrays(source.surface_get_primitive_type(i),arrays)
		result.surface_set_name(i,source.surface_get_name(i))
		result.surface_set_material(i,source.surface_get_material(i))
	return result

static func _surface(arrays:Array,cuts:Array[Rect2]) -> SurfaceTool:
	var result:=SurfaceTool.new()
	result.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xyz:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var paint:=arrays[Mesh.ARRAY_COLOR]!=null
	var mapped:=arrays[Mesh.ARRAY_TEX_UV]!=null
	for i in range(0,indices.size(),3):
		var tri:=[]
		var p:Vector3=xyz[indices[i]]
		var bounds:=Rect2(Vector2(p.x,p.z),Vector2.ZERO)
		for j in range(i,i+3):
			var k:=indices[j]
			var q:=xyz[k]
			bounds=bounds.expand(Vector2(q.x,q.z))
			tri.append([q,arrays[Mesh.ARRAY_TEX_UV][k] if mapped else Vector2.ZERO,
				arrays[Mesh.ARRAY_COLOR][k] if paint else Color.WHITE])
		var polygons:=[tri]
		for cut in cuts:
			if not bounds.intersects(cut,true):continue
			for axis:int in [0,1]:
				if bounds.position[axis]<cut.position[axis]:
					polygons=_split(polygons,axis*2,cut.position[axis])
				if bounds.end[axis]>cut.end[axis]:
					polygons=_split(polygons,axis*2,cut.end[axis])
		for poly:Array in polygons:
			for j in range(1,poly.size()-1):
				var a:=_lower(poly[0][0],cuts)
				var b:=_lower(poly[j][0],cuts)
				var c:=_lower(poly[j+1][0],cuts)
				if (b-a).cross(c-a).length_squared()<.00000000001:continue
				for id:int in [0,j,j+1]:
					if paint:result.set_color(poly[id][2])
					if mapped:result.set_uv(poly[id][1])
					result.add_vertex(a if id==0 else (b if id==j else c))
	result.generate_normals()
	result.index()
	return result

static func _lower(p:Vector3,cuts:Array[Rect2]) -> Vector3:
	var xz:=Vector2(p.x,p.z)
	for box in cuts:
		var distance:=xz.distance_to(xz.clamp(box.position,box.end))
		if distance<1.6:
			var ground:=minf(p.y,-.053)
			p.y=lerpf(ground,p.y,smoothstep(.001,1.6,distance))
	return p

static func _split(items:Array,axis:int,value:float) -> Array:
	var result:=[]
	for polygon:Array in items:
		var lower:=[]
		var upper:=[]
		var a:Array=polygon.back()
		var lo:=false
		var hi:=false
		for b:Array in polygon:
			var x:float=a[0][axis]-value
			var y:float=b[0][axis]-value
			if absf(x)<.000002:x=0.
			if absf(y)<.000002:y=0.
			if x*y<0.:
				var u:=x/(x-y)
				var mid:=[a[0].lerp(b[0],u),a[1].lerp(b[1],u),a[2].lerp(b[2],u)]
				lower.append(mid)
				upper.append(mid)
			if y<=0.:lower.append(b)
			if y>=0.:upper.append(b)
			lo=lo or y<0.
			hi=hi or y>0.
			a=b
		if not lo or not hi:result.append(polygon)
		else:
			result.append(lower)
			result.append(upper)
	return result
