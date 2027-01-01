extends Node3D

const Plan=preload("res://Plan.gd")
const Index=preload("res://games/Index.gd")
const SETTINGS="user://graphics.cfg"
const LEVELS=["Simple","Balanced","Detailed"]
var camera=Camera3D.new()
var angle=0.57
var focus=Vector3.ZERO
var centre=Vector3.ZERO
var walls=[]         # One node per side, hidden when it would block the view.
var stubs=[]         # Low walls shown in their place.
var models={}
var people=[]
var marker
var mats={}
var plan
var quality=2
const INK="212b41"
const MILK="fff0cd"
const LIGHT="56e9da"
const HEIGHT=1.92
const THICK=.12

# Textured materials: tile size in metres, gloss multiplier and bump strength.
const TEXTURED={"oak":[2.6,.8,.5],"walnut":[1.1,.75,.35],"terrazzo":[2.0,.9,.3],"carpet":[.8,1,1],"concrete":[3.2,.9,.4],
	"plaster":[1.2,1,.35],"brick":[1.5,1,.9],"paving":[3.0,1,.8],"grass":[1.9,1,1],"asphalt":[1.6,1,.8]}
# Plain materials, by the colour key the models use: real colour, roughness, metal.
const PLAIN={INK:["1d1f23",.46,0],MILK:["e4ddcd",.5,0],"b6bec7":["b9bdc2",.34,.85],"68798b":["8d9297",.3,.9],"bac8d2":["d5d9dc",.16,1],
	"858d96":["a5aab0",.3,.9],"181b23":["131417",.38,0],"d5ccb0":["cbc2a8",.55,0],"f16651":["a8322a",.26,0],"3baba8":["1c6468",.26,0],
	"f4ad41":["c28a23",.26,0],"8460ba":["4b3670",.26,0],"b65b3e":["a8593d",.9,0],"brass":["b08d4c",.28,.95],"leaf":["3d6b33",.55,0],
	"227477":["24484a",.4,0],"chrome":["dfe2e4",.1,1],"plinth":["e6e2d9",.62,0],"frame":["26272a",.35,.3],"white":["efebe2",.7,0]}
const WOODEN={"845043":"walnut","854630":"walnut","6d4632":"walnut","ad5738":"oak","b96841":"oak"}

func mat(key):
	if mats.has(key): return mats[key]
	var m=StandardMaterial3D.new()
	var parts=key.split(":")
	var name_=WOODEN.get(key,parts[0])
	if TEXTURED.has(name_):
		var spec=TEXTURED[name_]
		m.albedo_texture=load("res://art/materials/%s.jpg"%name_)
		m.normal_enabled=true
		m.normal_texture=load("res://art/materials/%s_n.jpg"%name_)
		m.normal_scale=spec[2]
		m.roughness_texture=load("res://art/materials/%s_r.jpg"%name_)
		m.roughness=spec[1]
		m.uv1_triplanar=true
		m.uv1_world_triplanar=name_!="walnut"
		m.uv1_scale=Vector3.ONE/spec[0]
		if parts.size()>1: m.albedo_color=Color(parts[1])
	elif name_=="glass":
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color=Color(.78,.9,.93,.13)
		m.roughness=.04
		m.metallic_specular=.9
	elif name_=="glow":
		m.albedo_color=Color(parts[1]).darkened(.3)
		m.emission_enabled=true
		m.emission=Color(parts[1])
		m.emission_energy_multiplier=float(parts[2]) if parts.size()>2 else 1.0
	elif name_=="tint":
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color=Color(parts[1])
	elif name_=="art":
		m.albedo_texture=load("res://art/screens/play_%s.png"%parts[1])
		m.roughness=.35
	elif name_=="screen":
		screen_material(m,load("res://art/screens/play_%s.png"%parts[1]))
	elif name_=="cloth":
		m.albedo_color=Color(parts[1])
		m.roughness=.95
	elif name_=="skin":
		m.albedo_color=Color(parts[1])
		m.roughness=.6
	elif key==LIGHT:
		m.albedo_color=Color("1c5c58")
		m.emission_enabled=true
		m.emission=Color(LIGHT)
		m.emission_energy_multiplier=.8
	else:
		var spec=PLAIN.get(key,[key,.45,0])
		m.albedo_color=Color(spec[0])
		m.roughness=spec[1]
		m.metallic=spec[2]
		if spec[1]<.3 and spec[2]==0:
			m.clearcoat_enabled=true
			m.clearcoat=.6
			m.clearcoat_roughness=.12
		elif spec[2]<.5:
			m.normal_enabled=true
			m.normal_texture=load("res://art/materials/skin_n.jpg")
			m.normal_scale=.22
			m.uv1_triplanar=true
			m.uv1_scale=Vector3.ONE*3
	if key=="leaf": m.cull_mode=BaseMaterial3D.CULL_DISABLED
	mats[key]=m
	return m

func screen_material(m,picture):
	# A lit tube behind glossy glass.
	m.albedo_color=Color.BLACK
	m.albedo_texture=picture
	m.emission_enabled=true
	m.emission_texture=picture
	m.emission_energy_multiplier=1.15
	m.roughness=.12
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

static var shapes={}

static func rounded(dims):
	# A box with softened edges. Shared normals across each bevel catch the light.
	if shapes.has(dims): return shapes[dims]
	var half=dims/2
	var r=minf(.014,minf(dims.x,minf(dims.y,dims.z))*.22)
	var points=PackedVector3Array()
	var normals=PackedVector3Array()
	var index=PackedInt32Array()
	var at=func(corner,axis): return corner*3+axis
	for corner in 8:
		var s=Vector3(1 if corner&1 else -1,1 if corner&2 else -1,1 if corner&4 else -1)
		for axis in 3:
			var p=s*(half-Vector3.ONE*r)
			p[axis]=s[axis]*half[axis]
			var n=Vector3.ZERO
			n[axis]=s[axis]
			points.append(p)
			normals.append(n)
	var tri=func(a,b,c):
		var out=(points[b]-points[a]).cross(points[c]-points[a])
		index.append_array([a,c,b] if out.dot(points[a]+points[b]+points[c])>0 else [a,b,c])
	for axis in 3:
		var u=1<<((axis+1)%3)
		var v=1<<((axis+2)%3)
		for side in [0,1<<axis]:
			tri.call(at.call(side,axis),at.call(side+u,axis),at.call(side+u+v,axis))
			tri.call(at.call(side,axis),at.call(side+u+v,axis),at.call(side+v,axis))
		# The four bevels that run along this axis.
		for a in [0,u]:
			for b in [0,v]:
				var c=a+b
				var d=c+(1<<axis)
				var one=(axis+1)%3
				var two=(axis+2)%3
				tri.call(at.call(c,one),at.call(c,two),at.call(d,two))
				tri.call(at.call(c,one),at.call(d,two),at.call(d,one))
	for corner in 8: tri.call(corner*3,corner*3+1,corner*3+2)
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=index
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	shapes[dims]=mesh
	return mesh

func add(parent,mesh,at,key):
	var node=MeshInstance3D.new()
	node.mesh=mesh
	node.material_override=mat(key)
	if key=="glass" or key.begins_with("tint"): node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.position=at
	return node

func box(parent,at,dims,col): return add(parent,rounded(dims),at,col)

func slab(parent,at,dims,col):
	# Square edges, for parts of the building that must meet without a seam.
	var shape=BoxMesh.new()
	shape.size=dims
	return add(parent,shape,at,col)

func picture(parent,at,dims,key):
	var face=QuadMesh.new()
	face.size=dims
	return add(parent,face,at,key)

func tube(parent,at,low,high,tall,key,sides=20):
	var shape=CylinderMesh.new()
	shape.bottom_radius=low
	shape.top_radius=high
	shape.height=tall
	shape.radial_segments=sides
	shape.rings=1
	return add(parent,shape,at,key)

func ball(parent,at,radius,key,stretch=Vector3.ONE):
	var shape=SphereMesh.new()
	shape.radius=radius
	shape.height=radius*2
	shape.radial_segments=18
	shape.rings=10
	var node=add(parent,shape,at,key)
	node.scale=stretch
	return node

func profile(parent,outline,x,wide,key):
	# A side panel cut to shape. The outline is a list of (z, height) points.
	var points=PackedVector3Array()
	var normals=PackedVector3Array()
	var index=PackedInt32Array()
	var faces=Geometry2D.triangulate_polygon(outline)
	for side in [-1,1]:
		var base=points.size()
		for p in outline:
			points.append(Vector3(x+side*wide/2,p.y,p.x))
			normals.append(Vector3(side,0,0))
		for i in range(0,faces.size(),3):
			var t=[faces[i],faces[i+1],faces[i+2]]
			var a=outline[t[0]]
			var turn=(outline[t[1]]-a).cross(outline[t[2]]-a)
			if (turn>0)!=(side>0): t.reverse()
			for k in t: index.append(base+k)
	var clockwise=Geometry2D.is_polygon_clockwise(outline)
	for i in outline.size():
		var a=outline[i]
		var b=outline[(i+1)%outline.size()]
		var out=(b-a).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon((a+b)/2+out*.004,outline): out=-out
		var base=points.size()
		for p in [[a,-1],[b,-1],[b,1],[a,1]]:
			points.append(Vector3(x+p[1]*wide/2,p[0].y,p[0].x))
			normals.append(Vector3(0,out.y,out.x))
		var n=(points[base+1]-points[base]).cross(points[base+2]-points[base])
		index.append_array([base,base+2,base+1,base,base+3,base+2] if n.dot(normals[base])>0 else [base,base+1,base+2,base,base+2,base+3])
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=index
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return add(parent,mesh,Vector3.ZERO,key)

var area=Vector2i(12,7)
var home=14.6        # Camera size that shows the whole room.
var shell: Node3D
var overlay: Node3D
var site_works: Node3D
var sun=DirectionalLight3D.new()
var air=Environment.new()
# Inside wall, outside wall and floor finishes for each building.
const LOOKS=["d9d2c3","b9c2c4","c5cbb9"]
const RUN=[Vector2i.RIGHT,Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN]    # Left to right along each wall.
const FLOORS=["oak","terrazzo","carpet:5d6a78","concrete"]

func world(t):
	return Vector3(t.x-(area.x-1)/2.0,0,t.y-(area.y-1)/2.0)

func bake(root):
	# Join the boxes into one mesh per material, so that a large museum stays
	# quick to draw. Computer screens and labels stay as they are.
	var tools={}
	for child in root.get_children():
		if not child is MeshInstance3D or child.material_override==null: continue
		var key=mats.find_key(child.material_override)
		if key==null or child.get_child_count()>0: continue
		if not tools.has(key):
			tools[key]=SurfaceTool.new()
			tools[key].begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[key].append_from(child.mesh,0,child.transform)
		root.remove_child(child)
		child.free()
	var joined=ArrayMesh.new()
	var clear=ArrayMesh.new()
	for key in tools:
		tools[key].set_material(mats[key])
		tools[key].commit(clear if key=="glass" else joined)
	for part in [[joined,"Joined"],[clear,"Glass"]]:
		if part[0].get_surface_count()==0: continue
		var mesh=MeshInstance3D.new()
		mesh.name=part[1]
		mesh.mesh=part[0]
		if part[1]=="Glass": mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mesh)
	return root

func build(dims,style=0,doors=[Vector2i(dims.x/2,dims.y-1)],layout=null):
	area=dims
	for t in models: models[t].queue_free()
	models.clear()
	for t in scraps: scraps[t].queue_free()
	scraps.clear()
	lay_out(layout if layout else Plan.make(dims,doors),style)
	focus=centre
	camera.size=home
	orbit()

func lay_out(layout,style):
	# Everything that belongs to the building itself.
	plan=layout
	look=style
	var box_=plan.bounds()
	centre=(world(box_.position)+world(box_.end-Vector2i.ONE))/2
	home=13.2*(box_.size.x+box_.size.y)/19.0
	sun.directional_shadow_max_distance=reach()*2+home
	if shell: shell.free()
	shell=Node3D.new()
	add_child(shell)
	walls.clear()
	stubs.clear()
	floor_(style)
	outside_walls(style)
	inside_walls(style)
	spots()
	orbit()

func floor_(_style):
	var ground=Node3D.new()
	shell.add_child(ground)
	for cell in plan.cells:
		var at=world(cell)
		slab(ground,at-Vector3.UP*.02,Vector3(1,.04,1),FLOORS[plan.cells[cell]])
		slab(ground,at-Vector3.UP*.14,Vector3(1,.2,1),"concrete")
		if cell in plan.doors:
			box(ground,at+Vector3(0,.008,.08),Vector3(.9,.022,.66),"cloth:2b2724")
			slab(ground,at+Vector3(0,-.02,.6),Vector3(1,.04,.2),"concrete")
	# Street, pavement and lawn.
	var front=world(Vector2i(0,area.y-1)).z+.72
	slab(ground,Vector3(0,-.3,0),Vector3(160,.1,160),"grass")
	slab(ground,Vector3(0,-.28,front+1.6),Vector3(160,.13,3.6),"paving")
	slab(ground,Vector3(0,-.25,front+3.5),Vector3(160,.13,.2),"concrete")
	slab(ground,Vector3(0,-.27,front+8.6),Vector3(160,.1,10),"asphalt")
	for i in range(-16,17): slab(ground,Vector3(i*3,-.218,front+8.6),Vector3(1.5,.006,.12),"white")
	bake(ground)

func outside_walls(style):
	var paint="plaster:"+LOOKS[style]
	for i in 4:
		var side=Plan.SIDES[i]
		var wall=Node3D.new()
		var low=Node3D.new()
		for node in [wall,low]:
			shell.add_child(node)
			node.rotation.y=i*PI/2
		walls.append(wall)
		stubs.append(low)
		for cell in plan.cells:
			if plan.has(cell+side): continue
			var at=world(cell).rotated(Vector3.UP,-i*PI/2)+Vector3(0,0,-.5)
			if side==Vector2i.DOWN and cell in plan.doors:
				entrance(wall,at)
				continue
			# Fill the corner when the building turns away here.
			var corner=[-1,1].any(func(k): return not plan.has(cell+RUN[i]*k))
			var extra=0.0 if plan.has(cell+RUN[i]) else THICK
			var x=extra/2
			var wide=1+extra
			var n=cell.x if side.x==0 else cell.y
			slab(low,at+Vector3(x,.05,-THICK/2),Vector3(wide,.1,THICK),paint)
			slab(low,at+Vector3(x,-.13,-THICK/2),Vector3(wide,.26,THICK+.01),"brick")
			var layers=[[-THICK*.25,THICK*.5,paint],[-THICK*.75,THICK*.5,"brick"]]
			if posmod(n,2)==0 and not corner:
				for layer in layers:
					for part in [[0,.29,1,.58],[0,1.81,1,.22],[-.43,1.14,.14,1.12],[.43,1.14,.14,1.12]]:
						slab(wall,at+Vector3(part[0],part[1],layer[0]),Vector3(part[2],part[3],layer[1]),layer[2])
				window(wall,at+Vector3(0,1.14,-THICK/2))
			else:
				for layer in layers: slab(wall,at+Vector3(x,HEIGHT/2,layer[0]),Vector3(wide,HEIGHT,layer[1]),layer[2])
				if not corner and posmod(n,4)==1: poster(wall,at+Vector3(0,1.16,.012),absi(n*3+i*5+cell.x+cell.y))
			slab(wall,at+Vector3(x,-.13,-THICK/2),Vector3(wide,.26,THICK+.01),"brick")
			slab(wall,at+Vector3(x,.07,.012),Vector3(wide,.14,.024),"white")
			slab(wall,at+Vector3(x,HEIGHT+.02,-THICK/2),Vector3(wide,.04,THICK+.05),"concrete")
		bake(wall)
		bake(low)

func window(parent,at):
	for x in [-.34,.34,0]: box(parent,at+Vector3(x,0,0),Vector3(.045 if x else .026,1.12,.07),"frame")
	for y in [-.54,.54,.2]: box(parent,at+Vector3(0,y,0),Vector3(.72,.045 if y!=.2 else .026,.07),"frame")
	slab(parent,at,Vector3(.68,1.08,.012),"glass")
	box(parent,at+Vector3(0,-.575,.075),Vector3(.8,.035,.13),"white")

func poster(parent,at,n):
	box(parent,at,Vector3(.66,.8,.035),"walnut")
	slab(parent,at+Vector3(0,0,.016),Vector3(.59,.73,.008),"white")
	picture(parent,at+Vector3(0,.06,.0215),Vector2(.48,.315),"art:"+Index.GAMES.keys()[n%Index.GAMES.size()].to_lower())
	slab(parent,at+Vector3(0,-.2,.0205),Vector3(.26,.02,.001),"frame")
	# Brass picture light.
	tube(parent,at+Vector3(0,.49,.1),.018,.018,.34,"brass").rotation.z=PI/2
	box(parent,at+Vector3(0,.48,.04),Vector3(.02,.02,.12),"brass")

func entrance(parent,at):
	for x in [-.48,.48]: box(parent,at+Vector3(x,.9,-.06),Vector3(.05,1.8,.1),"frame")
	box(parent,at+Vector3(0,1.72,-.06),Vector3(1,.06,.1),"frame")
	slab(parent,at+Vector3(0,1.84,-.06),Vector3(1,.18,.1),"frame")
	# The doors stand open.
	for side in [-1,1]:
		slab(parent,at+Vector3(side*.45,.88,-.28),Vector3(.014,1.6,.42),"glass")
		box(parent,at+Vector3(side*.45,.92,-.44),Vector3(.045,.5,.03),"brass")

func inside_walls(style):
	var group=Node3D.new()
	shell.add_child(group)
	var paint="plaster:"+LOOKS[style]
	for e in plan.inner:
		var pair=Plan.sides_of(e)
		var at=(world(pair[0])+world(pair[1]))/2
		var turned=e.z==0
		var put=func(offset,dims,key,soft=false):
			if turned:
				offset=Vector3(offset.z,offset.y,offset.x)
				dims=Vector3(dims.z,dims.y,dims.x)
			return box(group,at+offset,dims,key) if soft else slab(group,at+offset,dims,key)
		if plan.inner[e]==Plan.WALL:
			# Solid below and glazed above, so the next room stays in view.
			put.call(Vector3(0,.41,0),Vector3(1.09,.82,.09),paint)
			put.call(Vector3(0,.06,0),Vector3(1.11,.12,.11),"white")
			put.call(Vector3(0,.835,0),Vector3(1.11,.035,.12),"walnut")
			put.call(Vector3(0,1.25,0),Vector3(1,.8,.012),"glass")
			put.call(Vector3(0,1.67,0),Vector3(1.05,.05,.06),"frame",true)
			for x in [-.5,.5]: put.call(Vector3(x,1.25,0),Vector3(.035,.82,.05),"frame",true)
		else:
			for x in [-.47,.47]: put.call(Vector3(x,.85,0),Vector3(.08,1.7,.13),"walnut",true)
			put.call(Vector3(0,1.68,0),Vector3(1.06,.09,.14),"walnut",true)
			put.call(Vector3(0,.004,0),Vector3(.88,.012,.14),"brass",true)
	bake(group)

func detailed(): return RenderingServer.get_current_rendering_method()=="forward_plus"

func spots():
	# Warm pools of light from ceiling tracks. The older renderer allows too few
	# lights on one surface, so it goes without.
	if not detailed() or quality==0: return
	for cell in plan.cells:
		if posmod(cell.x,3)!=1 or posmod(cell.y,3)!=1: continue
		var lamp=SpotLight3D.new()
		lamp.position=world(cell)+Vector3(0,3.4,0)
		lamp.rotation.x=-PI/2
		lamp.light_color=Color("ffdcae")
		lamp.light_energy=2.1
		lamp.spot_range=5
		lamp.spot_angle=38
		lamp.spot_attenuation=.7
		lamp.light_specular=.6
		shell.add_child(lamp)

func _ready():
	add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.far=260
	camera.size=14.6
	camera.current=true
	var config=ConfigFile.new()
	if config.load(SETTINGS)==OK: quality=clampi(config.get_value("graphics","level",2),0,2)
	var env=WorldEnvironment.new()
	var sky=ProceduralSkyMaterial.new()
	sky.sky_top_color=Color("8fa6bd")
	sky.sky_horizon_color=Color("e7e1d4")
	sky.ground_horizon_color=Color("cdbfa9")
	sky.ground_bottom_color=Color("5b5046")
	air.sky=Sky.new()
	air.sky.sky_material=sky
	air.background_mode=Environment.BG_COLOR
	air.background_color=Color("1c2415")
	air.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	air.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	air.ambient_light_energy=.55
	air.tonemap_mode=Environment.TONE_MAPPER_ACES
	air.tonemap_white=5
	env.environment=air
	add_child(env)
	sun.rotation_degrees=Vector3(-52,-32,0)
	sun.light_color=Color("fff0d8")
	sun.light_energy=1.15
	sun.light_angular_distance=1.2
	sun.shadow_enabled=true
	sun.shadow_blur=1.4
	sun.shadow_bias=.06
	sun.shadow_normal_bias=2.5
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	marker=box(self,Vector3.ZERO,Vector3(.98,.02,.98),"tint:56e9da70")
	apply_quality()
	build(area)

func set_quality(level):
	quality=level
	var config=ConfigFile.new()
	config.set_value("graphics","level",level)
	config.save(SETTINGS)
	apply_quality()
	if plan: lay_out(plan,look)

var look=0         # Which building, for its wall colour.

func apply_quality():
	var fine=detailed()
	# The basic renderer adds light differently and would look washed out.
	sun.light_energy=1.15 if fine else .7
	air.ambient_light_energy=.55 if fine else .32
	air.ssao_enabled=fine and quality>0
	air.ssao_radius=.7
	air.ssao_intensity=2.2
	air.ssil_enabled=fine and quality>1
	air.ssil_intensity=.8
	air.glow_enabled=quality>0
	air.glow_intensity=.35
	air.glow_bloom=.02
	get_viewport().msaa_3d=[Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X][quality]
	RenderingServer.directional_shadow_atlas_set_size([2048,4096,8192][quality],true)
	if fine: RenderingServer.directional_soft_shadow_filter_set_quality([1,2,4][quality])

func reach(): return 18*maxf(1,home/14.6)

func orbit():
	var far=reach()
	camera.position=focus+Vector3.UP*.6+Vector3(sin(angle),lerpf(.31,.875,smoothstep(2.4,6,camera.size)),cos(angle))*far
	camera.look_at(focus+Vector3.UP*.6)
	for i in walls.size():
		walls[i].visible=walls[i].basis.z.dot(camera.basis.z)>.01
		stubs[i].visible=not walls[i].visible

func spot(mouse):
	# Floor position under the mouse, in tiles.
	var p=Plane(Vector3.UP,0).intersects_ray(camera.project_ray_origin(mouse),camera.project_ray_normal(mouse))
	return Vector2(p.x+area.x/2.0,p.z+area.y/2.0)

func mark_out(shapes_):
	# Coloured floor areas and wall lines while building works are planned.
	if overlay: overlay.free()
	overlay=Node3D.new()
	add_child(overlay)
	for shape in shapes_:
		var rect=shape[0]
		var middle=Vector3(rect.get_center().x-area.x/2.0,shape[2],rect.get_center().y-area.y/2.0)
		slab(overlay,middle,Vector3(maxf(rect.size.x,.12),.03,maxf(rect.size.y,.12)),"tint:"+shape[1])

func scaffold(cells):
	if site_works: site_works.free()
	site_works=Node3D.new()
	add_child(site_works)
	for cell in cells:
		var at=world(cell)
		slab(site_works,at-Vector3.UP*.1,Vector3(1,.16,1),"concrete:c0a684")
		for side in Plan.SIDES:
			# Nothing on the side that is already the museum wall.
			if cells.has(cell+side) or (plan.has(cell+side) and not plan.has(cell)): continue
			var out=Vector3(side.x,0,side.y)*.5
			var flat=Vector3(1 if side.x==0 else .04,1,1 if side.y==0 else .04)
			for x in [-.5,.5]: tube(site_works,at+out+Vector3(side.y,0,side.x)*x+Vector3.UP*.95,.025,.025,1.9,"68798b",10)
			for y in [.55,1.8]: box(site_works,at+out+Vector3.UP*y,Vector3(flat.x,.035,flat.z),"68798b")
			slab(site_works,at+out+Vector3.UP*.24,Vector3(flat.x,.46,flat.z),"glow:b85c1e:0.05")
	bake(site_works)

func pick(mouse,objects):
	var ray=camera.project_ray_normal(mouse)
	var start=camera.project_ray_origin(mouse)
	var tile=Vector2i(spot(mouse).floor())
	if objects:
		var dist=INF
		for t in models:
			var end=models[t].get_meta("end",Vector3.ZERO)
			var bounds=AABB(world(t)+end.min(Vector3.ZERO)-Vector3(.39,0,.39),Vector3(.78,models[t].get_meta("height"),.78)+end.abs())
			var hit=bounds.intersects_ray(start,ray)
			if hit!=null and hit.distance_to(start)<dist:
				dist=hit.distance_to(start)
				tile=t
	return tile

func model(o):
	var root=Node3D.new()
	add_child(root)
	var kind=o.get("kind",["Computers","Arcade","Plant","Bench","Café","Speaker"][o.id])
	var accent=["f16651","3baba8","f4ad41","8460ba"][abs(o.get("name",kind).hash())%4]
	root.set_meta("height",1.18)
	if kind=="Plant":
		tube(root,Vector3(0,.2,0),.15,.22,.4,"b65b3e",28)
		tube(root,Vector3(0,.385,0),.235,.235,.04,"b65b3e",28)
		tube(root,Vector3(0,.4,0),.2,.2,.02,"cloth:2c1d13")
		for i in 16: leaf(root,i)
	elif kind=="Bench":
		for x in [-.33,.33]:
			for z in [-.17,.17]: box(root,Vector3(x,.17,z),Vector3(.04,.34,.04),INK)
			box(root,Vector3(x,.32,0),Vector3(.04,.035,.4),INK)
			box(root,Vector3(x,.52,-.2),Vector3(.04,.42,.035),INK)
		for i in 5: box(root,Vector3(0,.355,-.17+i*.088),Vector3(.94,.035,.076),"ad5738")
		for i in 3: box(root,Vector3(0,.5+i*.095,-.175),Vector3(.94,.078,.03),"ad5738")
	elif kind=="Café":
		box(root,Vector3(0,.04,0),Vector3(.8,.08,.6),INK)
		box(root,Vector3(0,.35,0),Vector3(.86,.56,.66),"227477")
		for i in 12: box(root,Vector3(-.4+i*.0727,.35,.335),Vector3(.045,.54,.025),"845043")
		box(root,Vector3(0,.65,0),Vector3(.94,.045,.76),"concrete:ffffff")
		# Espresso machine.
		box(root,Vector3(-.2,.87,-.1),Vector3(.38,.26,.3),"b6bec7")
		box(root,Vector3(-.2,1.015,-.1),Vector3(.4,.03,.34),INK)
		box(root,Vector3(-.2,.7,.03),Vector3(.38,.05,.34),INK)
		for x in [-.3,-.1]:
			tube(root,Vector3(x,.84,.09),.035,.035,.05,"chrome")
			box(root,Vector3(x,.815,.15),Vector3(.022,.022,.13),INK)
		box(root,Vector3(-.2,.93,.055),Vector3(.1,.03,.01),LIGHT)
		for j in 2+o.level:
			tube(root,Vector3(.1+j%2*.11+int(j/2)*.06,.715,.2-int(j/2)*.13),.032,.042,.075,"white")
		# Cakes under glass.
		tube(root,Vector3(.27,.685,-.17),.13,.13,.02,"walnut")
		for j in 3: tube(root,Vector3(.27+.055*sin(j*2.1),.72,-.17+.055*cos(j*2.1)),.035,.042,.055,["skin:8a4f2b","skin:d8a866","skin:5a2f22"][j])
		ball(root,Vector3(.27,.69,-.17),.125,"glass",Vector3(1,1.2,1))
		if o.level>0:
			for x in [-.43,.43]: tube(root,Vector3(x,1.03,-.3),.016,.016,.76,"68798b")
			for i in 8: box(root,Vector3(i*.118-.413,1.4,-.02),Vector3(.118,.03,.8),"cloth:ece5d6" if i%2 else "cloth:8f2d27").rotation.x=.16
	elif kind=="Speaker":
		box(root,Vector3(0,.09,0),Vector3(.5,.18,.46),INK)
		box(root,Vector3(0,.72,0),Vector3(.44,1.08,.4),"6d4632")
		box(root,Vector3(0,.72,.205),Vector3(.38,1.0,.02),INK)
		for part in [[.5,.15],[.86,.1],[1.09,.055]]:
			dial(root,0,part[0],.225,part[1],.03,"b6bec7")
			dial(root,0,part[0],.24,part[1]*.78,.03,"181b23")
			dial(root,0,part[0],.256,part[1]*.3,.03,accent)
		box(root,Vector3(.13,1.18,.222),Vector3(.05,.03,.02),LIGHT)
		root.set_meta("height",1.3)
	elif kind=="Pinball":
		pinball(root,accent,o.broken)
	elif kind=="Arcade":
		arcade(root,o,accent)
	else:
		# Painted plinth with a recessed base.
		box(root,Vector3(0,.035,0),Vector3(.66,.07,.56),INK)
		box(root,Vector3(0,.33,0),Vector3(.78,.52,.68),"plinth")
		box(root,Vector3(0,.615,0),Vector3(.88,.05,.78),"845043")
		box(root,Vector3(0,.43,.341),Vector3(.5,.13,.012),"brass")
		box(root,Vector3(0,.43,.346),Vector3(.48,.11,.008),INK)
		if kind in ["Cameras","Cinema","Audio"]:
			# Small pieces sit in a glass case.
			slab(root,Vector3(0,.98,0),Vector3(.84,.68,.74),"glass")
			for x in [-.42,.42]:
				for z in [-.37,.37]: box(root,Vector3(x,.98,z),Vector3(.012,.68,.012),"brass")
			for y in [.645,1.325]:
				for z in [-.37,.37]: box(root,Vector3(0,y,z),Vector3(.85,.012,.012),"brass")
				for x in [-.42,.42]: box(root,Vector3(x,y,0),Vector3(.012,.012,.75),"brass")
			root.set_meta("height",1.33)
		if o.get("name","").begins_with("Amstrad CPC"):
			cpc(root,o.name.ends_with("464"),o.broken)
		else:
			display_item(root,kind,o.get("name",["Sinclair ZX81","Sinclair ZX Spectrum","Commodore 64"][o.level]),accent,o.broken)
	if o.has("name"):
		var plate=Label3D.new()
		plate.text=o.name
		plate.font_size=32
		plate.pixel_size=minf(.0016,.024/maxi(1,o.name.length()))
		plate.outline_size=5
		plate.position=Vector3(0,.43,.352)
		if kind=="Arcade": plate.position=Vector3(0,1.565,.118)
		if kind=="Pinball": plate.position=Vector3(0,.69,1.402)
		root.add_child(plate)
	if o.broken:
		var sign=Label3D.new()
		sign.text="OUT OF ORDER"
		sign.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		sign.modulate=Color("ff754e")
		sign.outline_size=14
		sign.pixel_size=.003
		sign.position.y=root.get_meta("height")+.25
		root.add_child(sign)
	return root

func look_of(o):
	# Only what changes the model, so counting visits does not rebuild it.
	return hash([o.id,o.level,o.broken,o.get("kind"),o.get("name"),o.get("turn",0)])

func sync(tiles,guests,t):
	for cell in models.keys():
		if not tiles.has(cell) or models[cell].get_meta("key")!=look_of(tiles[cell]):
			models[cell].queue_free()
			models.erase(cell)
	for cell in tiles:
		if not models.has(cell):
			var obj=bake(model(tiles[cell]))
			obj.position=world(cell)
			obj.rotation.y=tiles[cell].get("turn",0)*PI/2
			if tiles[cell].get("kind")=="Pinball": obj.set_meta("end",obj.basis.z)
			obj.set_meta("key",look_of(tiles[cell]))
			models[cell]=obj
	marker.visible=plan.has(t)
	marker.position=world(t)
	var index=0
	for g in guests:
		var dest=g.dest
		var from=world(g.cell)
		var step=world(g.next)-from
		var phase=g.phase
		var at=from+step*phase
		if g.party==1: at+=Vector3(-step.z,0,step.x)*sin(phase*PI)*.09
		for member in g.party:
			var child=member>0 and (g.party==2 or member>1)
			if index>=people.size(): people.append(visitor(child))
			elif people[index].get_meta("child")!=child:
				people[index].queue_free()
				people[index]=visitor(child)
			var person=people[index]
			person.scale=Vector3.ONE*(.69 if child else 1.0)
			var delta=Vector3((member%2-.5)*.49,0,(int(member/2)-.5)*.44) if g.party>1 else Vector3.ZERO
			person.position=at+delta
			var direction=step if g.cell!=g.next else world(dest)-at
			person.rotation.y=lerp_angle(person.rotation.y,atan2(direction.x,direction.z),.22)
			var stride=sin(g.age*10+member)*.45 if g.cell!=g.next else 0.0
			person.position.y=.04*abs(stride)
			person.get_child(0).rotation.x=stride
			person.get_child(1).rotation.x=-stride
			index+=1
	while people.size()>index: people.pop_back().queue_free()

func visitor(child=false):
	# Two hinged legs come first, because walking swings them.
	var person=Node3D.new()
	add_child(person)
	var top="cloth:"+["2f4a63","7d2f2b","b8862f","4a4458","39584a","c9c2b4","2b2c30","8a6a50"].pick_random()
	var bottom="cloth:"+["23262d","2f3b50","5b5347","3a322c"].pick_random()
	var skin="skin:"+["e2ab86","c98d68","9a6444","6d442e","52321f"].pick_random()
	person.set_meta("child",child)
	var hair="cloth:"+["241a15","3b2619","6b4526","16161a","8d7a66","b9b3aa"][randi()%(4 if child else 6)]
	for side in [-1,1]:
		var leg=Node3D.new()
		person.add_child(leg)
		leg.position=Vector3(.062*side,.44,0)
		tube(leg,Vector3(0,-.2,0),.04,.062,.4,bottom,12)
		ball(leg,Vector3(0,-.41,.03),.05,"cloth:1b1a1a",Vector3(.85,.62,1.7))
		bake(leg)
	var body=Node3D.new()
	person.add_child(body)
	ball(body,Vector3(0,.47,0),.115,bottom,Vector3(1,.7,.74))
	tube(body,Vector3(0,.6,0),.108,.128,.28,top,16).scale.z=.7
	ball(body,Vector3(0,.735,0),.128,top,Vector3(1.08,.52,.74))
	for side in [-1,1]:
		var lean=.16*side
		tube(body,Vector3(.158*side,.64,0),.034,.043,.22,top,10).rotation.z=lean
		tube(body,Vector3(.182*side,.47,.02),.024,.031,.19,top if randf()<.5 else skin,10).rotation.z=lean*.4
		ball(body,Vector3(.186*side,.365,.03),.031,skin,Vector3(.8,1.2,1))
	tube(body,Vector3(0,.82,0),.043,.04,.09,skin,12)
	ball(body,Vector3(0,.92,.006),.088,skin,Vector3(.9,1.15,1))
	ball(body,Vector3(0,.945,-.016),.095,hair,Vector3(.97,1.02,1.02))
	ball(body,Vector3(0,.915,.096),.013,skin)
	if randf()<.4: box(body,Vector3(0,.62,-.125),Vector3(.19,.24,.09),"cloth:"+["46382b","2d3f35","58262a"].pick_random())
	bake(body)
	person.rotation.y=randf()*TAU
	return person

func leaf(root,i):
	# One curved blade, folded along its length.
	var around=i*2.4
	var spread=.1+.3*fmod(i*.37,1)
	var tall=.52+.34*fmod(i*.61,1)
	var points=PackedVector3Array()
	var normals=PackedVector3Array()
	var index=PackedInt32Array()
	for k in 6:
		var t=k/5.0
		var middle=Vector3(spread*t*t*1.5,.4+tall*(t-.38*t*t),0)
		var wide=.055*sin(minf(1,t*1.25+.12)*PI*.86)*(1-t*.35)
		for side in [-1,0,1]:
			points.append((middle+Vector3(0,absf(side)*.014,side*wide)).rotated(Vector3.UP,around))
			normals.append(Vector3(-t*.8,1,side*.45).normalized().rotated(Vector3.UP,around))
	for k in 5:
		for side in 2:
			var a=k*3+side
			index.append_array([a,a+3,a+1,a+1,a+3,a+4])
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=index
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	add(root,mesh,Vector3.ZERO,"leaf")

const CABINET=[Vector2(-.44,.05),Vector2(.26,.05),Vector2(.3,.68),Vector2(.44,.82),Vector2(.44,.89),Vector2(.08,1),Vector2(-.06,1.39),Vector2(.12,1.46),Vector2(.12,1.68),Vector2(-.44,1.68)]

func arcade(root,o,accent):
	root.set_meta("height",1.68)
	var title=o.get("name","Arcade")
	var outline=PackedVector2Array(CABINET)
	for x in [-.335,.335]: profile(root,outline,x,.035,accent)
	box(root,Vector3(0,.03,-.08),Vector3(.6,.06,.62),INK)
	box(root,Vector3(0,.4,-.09),Vector3(.64,.7,.68),INK)
	box(root,Vector3(0,1.2,-.3),Vector3(.64,.94,.26),INK)
	box(root,Vector3(0,1.66,-.16),Vector3(.64,.025,.54),INK)
	# Coin door.
	box(root,Vector3(0,.36,.255),Vector3(.3,.36,.02),"858d96")
	for x in [-.065,.065]:
		box(root,Vector3(x,.43,.267),Vector3(.07,.1,.012),INK)
		box(root,Vector3(x,.44,.275),Vector3(.03,.05,.006),"glow:d8361f:0.9" if not o.broken else INK)
	box(root,Vector3(0,.25,.267),Vector3(.13,.06,.01),INK)
	# Sloping control panel.
	var deck=Node3D.new()
	deck.position=Vector3(0,.915,.25)
	deck.rotation.x=.29
	var put=func(part):
		part.reparent(root,false)
		part.transform=deck.transform*part.transform
	put.call(box(deck,Vector3.ZERO,Vector3(.635,.03,.4),INK))
	put.call(box(deck,Vector3(0,.017,0),Vector3(.6,.006,.36),accent))
	if title in ["Sega Out Run","Sega Virtua Racing","Namco Ridge Racer","Sega Daytona USA"]:
		var ring=TorusMesh.new()
		ring.inner_radius=.1
		ring.outer_radius=.128
		ring.rings=28
		ring.ring_segments=10
		add(root,ring,Vector3(0,1.04,.27),INK).rotation.x=1.05
		add(root,tube(root,Vector3.ZERO,.035,.035,.03,"858d96").mesh,Vector3(0,1.04,.27),"858d96").rotation.x=1.05
		box(root,Vector3(0,1.04,.27),Vector3(.21,.02,.018),"858d96")
		tube(root,Vector3(0,.98,.24),.022,.03,.13,INK).rotation.x=1.05
	else:
		for side in [-1,1]:
			put.call(tube(deck,Vector3(side*.2,.022,.02),.04,.045,.012,INK))
			put.call(tube(deck,Vector3(side*.2,.07,.02),.008,.008,.1,"chrome",10))
			put.call(ball(deck,Vector3(side*.2,.13,.02),.026,"b3121d" if side<0 else "1a3fa0"))
			for j in 3: put.call(tube(deck,Vector3(side*.2-.09*side-.045*j*side,.028,.05-.018*j),.016,.018,.018,["d9b21c","d8d4ca","b3121d"][j],14))
	deck.free()
	# Tilted screen behind a dark bezel.
	var tilt=-.345
	box(root,Vector3(0,1.195,-.045),Vector3(.635,.44,.03),"181b23").rotation.x=tilt
	if not o.broken:
		picture(root,Vector3(0,1.2,-.027),Vector2(.52,.36),"screen:"+Index.pick(o,title).to_lower()).rotation.x=tilt
	# Lit title panel.
	box(root,Vector3(0,1.565,.1),Vector3(.635,.19,.02),INK)
	slab(root,Vector3(0,1.565,.108),Vector3(.6,.16,.012),INK if o.broken else "glow:%s:0.55"%mat(accent).albedo_color.to_html(false))

func pinball(root,accent,broken):
	root.set_meta("height",1.44)
	for x in [-.32,.32]:
		for z in [-.23,1.26]:
			box(root,Vector3(x,.34,z),Vector3(.065,.72,.065),"68798b")
	box(root,Vector3(0,.68,.5),Vector3(.8,.28,1.78),accent)
	box(root,Vector3(0,1.18,-.29),Vector3(.85,.8,.22),INK)
	box(root,Vector3(0,1.31,-.165),Vector3(.74,.38,.04),accent)
	for i in 5:
		box(root,Vector3((i-2)*.13,1.3,-.13),Vector3(.08,.24-abs(i-2)*.06,.04),MILK)
	box(root,Vector3(0,1.01,-.16),Vector3(.48,.1,.04),INK if broken else LIGHT)
	var deck=Node3D.new()
	root.add_child(deck)
	deck.position=Vector3(0,.87,.57)
	deck.rotation.x=.09
	box(deck,Vector3.ZERO,Vector3(.78,.06,1.61),"273452")
	for side in [-1,1]:
		box(deck,Vector3(side*.38,.05,0),Vector3(.04,.11,1.63),"bac8d2")
		box(deck,Vector3(side*.14,.065,.53),Vector3(.23,.05,.065),MILK).rotation.y=side*.42
		box(deck,Vector3(side*.24,.07,.24),Vector3(.06,.09,.28),accent).rotation.y=side*.42
	for i in 5:
		var bumper=MeshInstance3D.new()
		var disc=CylinderMesh.new()
		disc.top_radius=.09
		disc.bottom_radius=.07
		disc.height=.085
		bumper.mesh=disc
		bumper.material_override=mat(accent if i%2 else MILK)
		deck.add_child(bumper)
		bumper.position=Vector3((i%3-1)*.21+.09*int(i/3),.09,-.51+.29*int(i/3))
	box(deck,Vector3(.31,.07,.39),Vector3(.02,.06,.67),MILK)
	box(root,Vector3(.29,.69,1.44),Vector3(.09,.09,.13),INK)
	slab(root,Vector3(0,.965,.57),Vector3(.76,.008,1.58),"glass").rotation.x=.09
	if not broken: picture(root,Vector3(0,1.32,-.108),Vector2(.7,.42),"screen:pinball")

var ghost
var ghost_key
func preview(o,t,turn):
	if o==null:
		if ghost: ghost.visible=false
		return
	if ghost_key!=hash(o):
		if ghost: ghost.queue_free()
		ghost_key=hash(o)
		ghost=model(o)
		for child in ghost.find_children("*","MeshInstance3D",true,false):
			child.transparency=.38
	ghost.visible=true
	ghost.position=world(t)
	ghost.rotation.y=turn*PI/2

var scraps={}
func rubbish(cells):
	for t in scraps.keys():
		if not cells.has(t):
			scraps[t].queue_free()
			scraps.erase(t)
	for t in cells:
		if scraps.has(t): continue
		var group=Node3D.new()
		add_child(group)
		group.position=world(t)
		scraps[t]=group
		box(group,Vector3(0,.07,0),Vector3(.14,.13,.25),"cf4227").rotation.y=.62
		box(group,Vector3(.17,.03,.1),Vector3(.18,.045,.16),MILK).rotation.y=-.38

func cpc(root,tape,broken):
	var body="33343b" if tape else "55565b"
	box(root,Vector3(0,.9,-.14),Vector3(.61,.52,.39),"484b50")
	box(root,Vector3(-.034,.91,.06),Vector3(.48,.4,.025),"181f23")
	box(root,Vector3(-.034,.91,.076),Vector3(.425,.33,.01),"112f29" if tape else "183681")
	if not broken:
		crt(root,"Amstrad CPC 464" if tape else "Amstrad CPC 6128",Vector3(-.034,.91,.083),Vector2(.42,.322))
	for i in 9:
		box(root,Vector3(.248,.8+i*.025,.06),Vector3(.055,.01,.02),INK)
	box(root,Vector3(0,.681,.22),Vector3(.84,.078,.26),body)
	for row in 5:
		for col in 14:
			var cap="23242a"
			if tape and col==0: cap="e23e31"
			if tape and col==13: cap="48ad6c"
			if tape and row==4: cap="348ec7"
			box(root,Vector3(-.385+col*.041,.731,.142+row*.04),Vector3(.037,.022,.034),cap)
	box(root,Vector3(-.15,.731,.34),Vector3(.26,.022,.024),INK)
	if tape:
		box(root,Vector3(.303,.73,.19),Vector3(.185,.02,.126),"14181f")
		for x in [.26,.345]: box(root,Vector3(x,.745,.19),Vector3(.042,.012,.04),"858d96")
		for i in 6: box(root,Vector3(.223+i*.032,.742,.3),Vector3(.028,.028,.065),"777b80")
	else:
		box(root,Vector3(.42,.686,.22),Vector3(.008,.019,.19),"13151a")
		for i in 12: box(root,Vector3(.245+i%3*.045,.73,.15+int(i/3)*.045),Vector3(.038,.022,.038),"292932")

const BOOT={
	"Sinclair ZX80":preload("res://art/screens/zx80.png"),
	"Sinclair ZX81":preload("res://art/screens/zx81.png"),
	"BBC Micro Model B":preload("res://art/screens/bbc.png"),
	"Acorn Electron":preload("res://art/screens/electron.png"),
	"Sinclair ZX Spectrum":preload("res://art/screens/spectrum.png"),
	"ZX Spectrum +2":preload("res://art/screens/plus2.png"),
	"ZX Spectrum +3":preload("res://art/screens/plus3.png"),
	"Commodore VIC-20":preload("res://art/screens/vic.png"),
	"Commodore 64":preload("res://art/screens/c64.png"),
	"Commodore Amiga 500":preload("res://art/screens/a500.png"),
	"Amiga 1200":preload("res://art/screens/a1200.png"),
	"Atari 520ST":preload("res://art/screens/st.png"),
	"Amstrad CPC 464":preload("res://art/screens/cpc464.png"),
	"Amstrad CPC 6128":preload("res://art/screens/cpc6128.png"),
	"Amstrad PCW 8256":preload("res://art/screens/pcw.png"),
	"Dragon 32":preload("res://art/screens/dragon.png"),
	"Oric-1":preload("res://art/screens/oric.png"),
	"Acorn Archimedes A310":preload("res://art/screens/arch.png"),
	"Apple Macintosh 128K":preload("res://art/screens/mac.png"),
	"Raspberry Pi Model B":preload("res://art/screens/pi.png"),
}

func crt(root,title,at,dims):
	if not BOOT.has(title): return
	var glass=MeshInstance3D.new()
	glass.name="BootScreen"
	var face=QuadMesh.new()
	face.size=dims
	glass.mesh=face
	var surface=StandardMaterial3D.new()
	screen_material(surface,BOOT[title])
	glass.material_override=surface
	glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glass)
	glass.position=at

func dial(root,x,y,z,r,h,color,flat=false):
	var wheel=tube(root,Vector3(x,y,z),r,r,h,color,24)
	if not flat: wheel.rotation.x=PI/2

func display_item(root,kind,title,accent,broken):
	var black="181b23"
	var silver="b6bec7"
	var cream="d5ccb0"
	var red="ea493d"
	if kind=="Computers":
		var mac=title.begins_with("Apple")
		var compact=title.begins_with("Sinclair") or title=="Oric-1"
		var case_color=black if compact else cream
		if title=="Sinclair ZX80" or title=="Oric-1": case_color=MILK
		if title=="Commodore 64": case_color="ae987e"
		if title=="ZX Spectrum +2" or title=="Atari 520ST": case_color="99999e"
		if title=="ZX Spectrum +3": case_color=black
		var height=1.07 if mac else .924
		box(root,Vector3(0,height,-.134),Vector3(.54 if mac else .69,.84 if mac else .55,.43),cream if mac or not compact else "414453")
		box(root,Vector3(0,height,.087),Vector3(.49 if mac else .61,.44,.025),black)
		if not broken: crt(root,title,Vector3(0,height,.103),Vector2(.456,.35) if mac else Vector2(.554,.416))
		if mac: box(root,Vector3(.084,.77,.084),Vector3(.19,.018,.012),black)
		if title=="Raspberry Pi Model B":
			box(root,Vector3(0,.67,.244),Vector3(.32,.025,.19),"25864a")
			box(root,Vector3(0,.701,.238),Vector3(.09,.044,.09),black)
			for x in [-.14,.14]:box(root,Vector3(x,.71,.23),Vector3(.07,.073,.09),silver)
			return
		var width=.51 if compact else .82
		box(root,Vector3(0,.68,.24),Vector3(width,.08,.244),case_color)
		for row in 5:
			for col in 14:
				var cap="42414a" if compact or title in ["Commodore 64","BBC Micro Model B"] else "eee7d6"
				if title=="BBC Micro Model B" and row==0: cap=red
				if title=="Sinclair ZX81": cap="101216"
				box(root,Vector3(width*(col-6.5)/15,.73,.163+row*.039),Vector3(width/16,.021,.032),cap)
		if title.contains("Spectrum"):
			for i in 4:
				box(root,Vector3(width*.36+i*.014,.699,.364),Vector3(.013,.043,.008),[red,"ffd441","45da68","408ee9"][i]).rotation.z=-.42
	elif kind=="Consoles":
		var portable=title.contains("Game Boy") or title in ["Nintendo DS","Sega Game Gear","PlayStation Portable","Nintendo Switch"]
		if portable:
			var tall=title in ["Nintendo Game Boy","Game Boy Color"]
			var width=.38 if tall else .74
			var height=.59 if tall else .38
			box(root,Vector3(0,.65+height/2,0),Vector3(width,height,.11),cream if tall else black)
			box(root,Vector3(.0,1.045 if tall else .85,.061),Vector3(.29 if tall else .42,.235,.02),"98a94a" if tall else "41769a")
			var x=width/2-.084
			var y=.784 if tall else .84
			for dims in [Vector3(.11,.035,.024),Vector3(.035,.11,.024)]:box(root,Vector3(-x,y,.078),dims,INK)
			for i in 2:dial(root,x+i*.05-.025,y+.04*i,.08,.024,.03,red)
			if title=="Nintendo Switch":
				for side in [-1,1]:box(root,Vector3(.33*side,.84,.002),Vector3(.09,.38,.112),"27c4e7" if side<0 else red)
		else:
			var cube=title=="Nintendo GameCube"
			var h=.38 if cube else .18
			var color="593e8a" if cube else (silver if title in ["Sony PlayStation","Super Nintendo","Nintendo Entertainment System","Sega Dreamcast"] else black)
			box(root,Vector3(0,.64+h/2,-.06),Vector3(.49 if cube else .68,h,.43),color)
			if title.contains("Nintendo 64") or title.contains("Atari") or title.contains("Mega Drive") or title=="Super Nintendo":
				box(root,Vector3(0,.65+h,-.1),Vector3(.32,.024,.05),INK)
				box(root,Vector3(0,.74+h,-.1),Vector3(.255,.18,.04),"555963")
			else:
				dial(root,0,.65+h,-.06,.184,.022,"505263" if color==black else INK,true)
			for j in 2:
				box(root,Vector3(-.14+j*.28,.69,.275),Vector3(.235,.066,.106),"444758")
				dial(root,-.077+j*.28,.73,.274,.022,.02,red,true)
				for dims in [Vector3(.07,.016,.022),Vector3(.022,.016,.07)]:box(root,Vector3(-.2+j*.28,.73,.274),dims,black)
	elif title.contains("Videostar"):
		box(root,Vector3(0,.764,0),Vector3(.8,.24,.55),silver)
		box(root,Vector3(-.09,.89,0),Vector3(.49,.024,.43),INK)
		for i in 6: box(root,Vector3(-.27+i*.061,.76,.284),Vector3(.05,.064,.03),black)
		box(root,Vector3(.226,.76,.284),Vector3(.2,.08,.028),INK)
	elif kind=="TV":
		var wood=title=="Bush TV22"
		box(root,Vector3(0,.944,0),Vector3(.78,.61,.48),"854630" if wood else "454858")
		box(root,Vector3(-.064,.954,.25),Vector3(.583,.48,.023),black)
		for i in 7:
			box(root,Vector3(-.295+.077*i,.95,.266),Vector3(.077,.426,.011),black if broken else "glow:"+["d8d8d8","cdbf3a","35b9b3","3fa557","ad4288","bf3b38","2f44a3"][i])
		for y in [.89,1.08]: dial(root,.306,y,.27,.052,.058,silver)
		for i in 5:box(root,Vector3(.302,.737+i*.019,.25),Vector3(.096,.008,.02),black)
	elif kind=="Cameras" or kind=="Cinema":
		var movie=kind=="Cinema"
		var vintage=movie and (title.contains("Bolex") or title.contains("Brownie"))
		box(root,Vector3(0,.845,0),Vector3(.39 if movie else .6,.38,.37 if movie else .23),black)
		box(root,Vector3(0,1.03,0),Vector3(.43 if movie else .61,.064,.234),silver)
		box(root,Vector3(0,1.092,0),Vector3(.19,.082,.145),INK)
		dial(root,.2 if not movie else .13,1.086,0,.056,.054,silver,true)
		for i in 4:dial(root,0,.85,.19+i*.05,[.175,.154,.139,.103][i],.066,[silver,black,INK,"162c43"][i])
		dial(root,-.034,.891,.377,.02,.009,"85b6c9")
		if vintage:
			for x in [-.153,.153]:
				dial(root,x,1.22,0,.15,.1,silver)
				dial(root,x,1.22,.06,.043,.035,black)
	elif kind=="Audio":
		if title.contains("CDP-101") or title.contains("D-50"):
			box(root,Vector3(0,.726,0),Vector3(.72,.17,.46),black)
			box(root,Vector3(-.128,.74,.24),Vector3(.39,.069,.02),"474650")
			box(root,Vector3(.182,.75,.24),Vector3(.147,.04,.022),LIGHT if not broken else INK)
			for i in 4:box(root,Vector3(.113+i*.048,.696,.24),Vector3(.032,.022,.025),silver)
			if title.contains("D-50"):dial(root,0,.825,0,.2,.02,INK,true)
		elif title.contains("DX7") or title.contains("808"):
			box(root,Vector3(0,.703,0),Vector3(.85,.125,.49),black)
			for i in 24:
				var x=(i-11.5)*.033
				var piano=title.contains("DX7")
				box(root,Vector3(x,.78,.114),Vector3(.03,.023,.225 if piano else .09),MILK if piano else [red,"f39745","f8ce55",cream][int(i/6)])
				if piano and i%7 in [0,1,3,4,5]:box(root,Vector3(x+.016,.801,.069),Vector3(.019,.023,.128),INK)
				if i%2==0:dial(root,x,.8,-.12,.022,.058,accent,true)
		elif title.contains("Technics") or title.contains("Dansette"):
			box(root,Vector3(0,.714,0),Vector3(.79,.145,.604),silver)
			for i in 3:dial(root,-.077,.798+i*.015,0,[.27,.248,.068][i],.018,[INK,black,red][i],true)
			box(root,Vector3(.226,.854,0),Vector3(.026,.022,.4),INK).rotation.y=-.3
		elif title.contains("iPod"):
			box(root,Vector3(0,.939,0),Vector3(.35,.59,.09),MILK)
			box(root,Vector3(0,1.096,.05),Vector3(.288,.19,.02),"97a9a2")
			dial(root,0,.82,.054,.123,.02,silver)
			dial(root,0,.82,.069,.055,.014,MILK)
		else:
			var walk=title.contains("Walkman")
			box(root,Vector3(0,.877,0),Vector3(.44,.47,.16),"305693" if walk else silver)
			box(root,Vector3(0,.9,.089),Vector3(.35,.21,.025),black)
			for x in [-.088,.088]:dial(root,x,.9,.11,.045,.02,MILK)
			for i in 5:box(root,Vector3(-.14+i*.07,.704,.093),Vector3(.058,.042,.04),red if i==0 else INK)
