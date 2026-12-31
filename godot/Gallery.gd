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
			m.emission=Color(col)*.25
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
	camera.size=14.6
	camera.current=true
	var env=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("142334")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("d3e1ff")
	env.environment.ambient_light_energy=0.48
	add_child(env)
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-58,-28,0)
	sun.light_energy=.52
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=38
	add_child(sun)
	box(self,Vector3(0,-0.24,0),Vector3(12.18,.36,7.18),"75473f")
	for x in 12:
		for y in 7:
			var c=["bc865e","c89469","ce9c72"][(x+2*y)%3]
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
	camera.position=focus+Vector3.UP*.6+Vector3(sin(angle)*16,14,cos(angle)*16)
	camera.look_at(focus+Vector3.UP*.6)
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
	elif kind=="Pinball":
		pinball(root,accent,o.broken)
	elif kind=="Arcade":
		box(root,Vector3(0,.42,0),Vector3(.67,.84,.83),accent)
		box(root,Vector3(0,1.18,-.29),Vector3(.69,.8,.44),INK)
		box(root,Vector3(0,1.18,-.06),Vector3(.55,.45,.04),LIGHT if not o.broken else INK)
		box(root,Vector3(0,1.56,-.19),Vector3(.76,.17,.53),accent)
		box(root,Vector3(0,.86,.15),Vector3(.72,.09,.68),INK)
		for j in 3:
			box(root,Vector3((j%3-1)*.19,.94,.34-.2*int(j/3)),Vector3(.08,.08,.08),MILK if j%2 else accent)
		root.set_meta("height",1.65)
	else:
		box(root,Vector3(0,.29,0),Vector3(.75,.58,.65),"845043")
		box(root,Vector3(0,.6,0),Vector3(.88,.08,.78),MILK)
		box(root,Vector3(0,.43,.33),Vector3(.45,.13,.025),accent)
		if o.get("name","").begins_with("Amstrad CPC"):
			cpc(root,o.name.ends_with("464"),o.broken)
		elif kind in ["Cameras","Cinema","Audio"]:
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
			if tiles[cell].get("kind")=="Pinball": obj.set_meta("end",obj.basis.z)
			obj.set_meta("key",hash(tiles[cell]))
			models[cell]=obj
	marker.visible=Rect2i(0,0,12,7).has_point(t)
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
			if index>=people.size(): people.append(visitor())
			var person=people[index]
			var child=member>0 and (g.party==2 or member>1)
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

func visitor():
	var person=Node3D.new()
	add_child(person)
	var shirt=["298ca0","d55348","e4a43b","795aab","37875d"].pick_random()
	var skin=["fabf8e","ad694a","734332"].pick_random()
	for x in [-.082,.082]: box(person,Vector3(x,.15,0),Vector3(.13,.3,.16),INK)
	box(person,Vector3(0,.45,0),Vector3(.32,.34,.23),shirt)
	box(person,Vector3(0,.76,0),Vector3(.29,.29,.28),skin)
	box(person,Vector3(0,.89,-.02),Vector3(.32,.11,.32),"492e2c")
	for side in [-1,1]:
		box(person,Vector3(.065*side,.76,.145),Vector3(.035,.044,.02),INK)
		box(person,Vector3(.2*side,.47,0),Vector3(.09,.21,.17),shirt)
		box(person,Vector3(.2*side,.32,0),Vector3(.085,.12,.12),skin)
	return person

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
		bumper.material_override=mats[accent if i%2 else MILK]
		deck.add_child(bumper)
		bumper.position=Vector3((i%3-1)*.21+.09*int(i/3),.09,-.51+.29*int(i/3))
	box(deck,Vector3(.31,.07,.39),Vector3(.02,.06,.67),MILK)
	box(root,Vector3(.29,.69,1.44),Vector3(.09,.09,.13),INK)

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
		var screen=Label3D.new()
		screen.text="Amstrad  %dK Microcomputer\n\nBASIC %s\nReady\n█"%[64 if tape else 128,"1.0" if tape else "1.1"]
		screen.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
		screen.font_size=22
		screen.pixel_size=.001
		screen.modulate=Color("72ff92" if tape else "ffed73")
		screen.position=Vector3(-.04,.96,.084)
		root.add_child(screen)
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
