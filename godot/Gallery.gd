extends Node3D

var camera=Camera3D.new()
var angle=0.57
var focus=Vector3.ZERO
var walls=[]
var models={}
var people=[]
var marker
var mats={}
const INK="212b41"
const MILK="fff0cd"
const LIGHT="56e9da"

func box(parent,at,dims,col):
	var mesh=MeshInstance3D.new()
	var shape=BoxMesh.new()
	shape.size=dims
	mesh.mesh=shape
	if not mats.has(col):
		var m=StandardMaterial3D.new()
		m.albedo_color=Color(col)
		if col==LIGHT:
			m.emission_enabled=true
			m.emission=Color(col)
		mats[col]=m
	mesh.material_override=mats[col]
	parent.add_child(mesh)
	mesh.position=at
	return mesh

func world(t):
	return Vector3(t.x-5.5,0,t.y-3)

func _ready():
	add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=12
	camera.current=true
	var env=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("142334")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("d3e1ff")
	env.environment.ambient_light_energy=0.65
	add_child(env)
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-58,-28,0)
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=38
	add_child(sun)
	box(self,Vector3(0,-0.24,0),Vector3(12.18,.36,7.18),"75473f")
	for x in 12:
		for y in 7:
			var c=["dba371","efbc85","e6b37b"][(x+2*y)%3]
			box(self,world(Vector2i(x,y))-Vector3.UP*.05,Vector3(.99,.1,.99),"218e90" if x==6 and y==6 else c)
	for i in 4:
		var wall=Node3D.new()
		add_child(wall)
		walls.append(wall)
		wall.rotation.y=i*PI/2
		var length=12 if i%2==0 else 7
		var z=-3.55 if i%2==0 else -6.05
		box(wall,Vector3(0,.96,z),Vector3(length,1.92,.1),"974f49")
		for h in [.12,1.89]:
			box(wall,Vector3(0,h,z+.06),Vector3(length,.14,.14),INK)
		for j in length:
			var x=j-length*.5+.5
			box(wall,Vector3(x,1.1,z+.07),Vector3(.88,1.23,.08),INK)
			if j%3==0:
				box(wall,Vector3(x,1.1,z+.13),Vector3(.73,1,.04),"ee8759")
				for k in 3:
					box(wall,Vector3(x,.87+k*.21,z+.17),Vector3(.48-k*.1,.11,.04),MILK)
			else:
				for dx in [-.2,.2]:
					for h in [.82,1.38]:
						box(wall,Vector3(x+dx,h,z+.12),Vector3(.35,.5,.04),"8ed7e6")
	marker=box(self,Vector3.ZERO,Vector3(.98,.025,.98),LIGHT)
	orbit()

func orbit():
	camera.position=focus+Vector3(sin(angle)*16,14,cos(angle)*16)
	camera.look_at(focus)
	for wall in walls:
		wall.visible=wall.basis.z.dot(camera.basis.z)>.01

func pick(mouse,objects):
	var ray=camera.project_ray_normal(mouse)
	var start=camera.project_ray_origin(mouse)
	var p=Plane(Vector3.UP,0).intersects_ray(start,ray)
	var tile=Vector2i(floor(p.x+6),floor(p.z+3.5))
	if objects:
		var dist=INF
		for t in models:
			var bounds=AABB(world(t)-Vector3(.39,0,.39),Vector3(.78,models[t].get_meta("height"),.78))
			var hit=bounds.intersects_ray(start,ray)
			if hit!=null and hit.distance_to(start)<dist:
				dist=hit.distance_to(start)
				tile=t
	return tile

func model(o):
	var root=Node3D.new()
	add_child(root)
	var kind=o.get("kind",["Computers","Arcade","Plant","Bench","Café"][o.id])
	var accent=["f16651","3baba8","f4ad41","8460ba"][abs(o.get("name",kind).hash())%4]
	root.set_meta("height",1.18)
	if kind=="Plant":
		box(root,Vector3(0,.17,0),Vector3(.38,.34,.38),"b65b3e")
		for i in 5:
			box(root,Vector3(.16*sin(i*2),.46,.16*cos(i*2)),Vector3(.18,.55,.19),"459665").rotation.z=.45*sin(i*2)
	elif kind=="Bench":
		for x in [-.32,.32]:box(root,Vector3(x,.16,0),Vector3(.08,.32,.42),INK)
		box(root,Vector3(0,.34,0),Vector3(.9,.09,.46),"ad5738")
		box(root,Vector3(0,.54,-.2),Vector3(.9,.32,.08),"b96841")
	elif kind=="Café":
		box(root,Vector3(0,.32,0),Vector3(.86,.64,.68),"227477")
		box(root,Vector3(0,.65,0),Vector3(.93,.07,.73),MILK)
		box(root,Vector3(-.19,.89,-.09),Vector3(.34,.42,.32),INK)
		box(root,Vector3(-.19,.99,.08),Vector3(.26,.08,.04),LIGHT)
		for j in 2+o.level:
			box(root,Vector3(.06+j*.1,.76,.12),Vector3(.09,.14,.12),accent)
		if o.level>0:
			for x in [-.4,.4]:box(root,Vector3(x,1,-.24),Vector3(.04,.8,.04),INK)
			for i in 8:box(root,Vector3(i*.12-.42,1.4,0),Vector3(.12,.09,.82),MILK if i%2 else "e45844")
	elif kind in ["Arcade","Pinball"]:
		var pin=kind=="Pinball"
		box(root,Vector3(0,.42,0),Vector3(.67,.84,.83),accent)
		box(root,Vector3(0,1.18,-.29),Vector3(.69,.8,.28 if pin else .44),INK)
		box(root,Vector3(0,1.18,-.06),Vector3(.55,.45,.04),LIGHT if not o.broken else INK)
		box(root,Vector3(0,1.56,-.19),Vector3(.76,.17,.53),accent)
		box(root,Vector3(0,.86,.15),Vector3(.72,.09,.68),INK)
		for j in (8 if pin else 3):
			box(root,Vector3((j%3-1)*.19,.94,.34-.2*int(j/3)),Vector3(.08,.08,.08),MILK if j%2 else accent)
		root.set_meta("height",1.65)
	else:
		box(root,Vector3(0,.29,0),Vector3(.75,.58,.65),"845043")
		box(root,Vector3(0,.6,0),Vector3(.88,.08,.78),MILK)
		box(root,Vector3(0,.43,.33),Vector3(.45,.13,.025),accent)
		if kind in ["Cameras","Cinema","Audio"]:
			box(root,Vector3(0,.86,0),Vector3(.66,.41,.31),INK)
			for i in (2 if kind!="Cameras" else 1):
				var reel=MeshInstance3D.new()
				var disc=CylinderMesh.new()
				disc.top_radius=.15
				disc.bottom_radius=.15
				disc.height=.16
				reel.mesh=disc
				root.add_child(reel)
				reel.rotation.x=PI/2
				reel.position=Vector3(0 if kind=="Cameras" else i*.35-.175,1.16 if kind=="Cinema" else .86,.19)
				reel.material_override=mats[MILK]
				box(root,reel.position+Vector3(0,0,.09),Vector3(.12,.12,.03),INK)
		else:
			box(root,Vector3(0,.92,-.11),Vector3(.72,.56,.44),MILK if kind=="Computers" else INK)
			box(root,Vector3(0,.93,.12),Vector3(.58,.39,.04),INK if o.broken else LIGHT)
			if kind!="TV":
				box(root,Vector3(0,.69,.26),Vector3(.56,.1,.19),accent)
				for i in 6:box(root,Vector3(i*.08-.2,.75,.26),Vector3(.05,.025,.08),INK)
	if o.broken:box(root,Vector3(0,1.8,0),Vector3(.22,.22,.22),"ff3825")
	return root

func sync(tiles,guests,t):
	for cell in models.keys():
		if not tiles.has(cell) or models[cell].get_meta("key")!=hash(tiles[cell]):
			models[cell].queue_free()
			models.erase(cell)
	for cell in tiles:
		if not models.has(cell):
			var obj=model(tiles[cell])
			obj.position=world(cell)
			obj.rotation.y=tiles[cell].get("turn",0)*PI/2
			obj.set_meta("key",hash(tiles[cell]))
			models[cell]=obj
	marker.visible=Rect2i(0,0,12,7).has_point(t)
	marker.position=world(t)
	while people.size()>guests.size():people.pop_back().queue_free()
	for i in guests.size():
		var g=guests[i]
		if i>=people.size():
			var person=Node3D.new()
			add_child(person)
			people.append(person)
			box(person,Vector3(0,.42,0),Vector3(.32,.38,.22),["358fa2","e86857","fdba4d"][i%3])
			box(person,Vector3(0,.75,0),Vector3(.26,.29,.26),"e6a470")
			box(person,Vector3(0,.87,0),Vector3(.29,.1,.29),INK)
			for x in [-.09,.09]:box(person,Vector3(x,.14,0),Vector3(.12,.28,.15),INK)
		var goal=world(g.dest)+Vector3(0,0,.55)
		people[i].position=world(Vector2i(6,6)).lerp(goal,clampf(min(g.age,8-g.age)/3,0,1))
		people[i].position.y=.035*abs(sin(g.age*9))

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
		for child in ghost.get_children():
			child.transparency=.38
	ghost.visible=true
	ghost.position=world(t)
	ghost.rotation.y=turn*PI/2
