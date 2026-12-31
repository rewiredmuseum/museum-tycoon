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

var area=Vector2i(12,7)
var home=14.6        # Camera size that shows the whole room.
var shell: Node3D
var sun=DirectionalLight3D.new()
const LOOKS=[    # Floor tiles, wall, panel and trim for each building.
	[["bc865e","c89469","ce9c72"],"974f49","ee8759"],
	[["8f9aa3","99a5ad","a3aeb6"],"45606e","f0b64a"],
	[["a9754a","b27e52","bb875a"],"3f6455","e9d8a6"]]

func world(t):
	return Vector3(t.x-(area.x-1)/2.0,0,t.y-(area.y-1)/2.0)

func bake(root):
	# Join the plain coloured boxes into one mesh per colour, so that a large
	# museum stays quick to draw. Screens, labels and anything special stay as they are.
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
	for key in tools:
		tools[key].set_material(mats[key])
		tools[key].commit(joined)
	var mesh=MeshInstance3D.new()
	mesh.name="Joined"
	mesh.mesh=joined
	root.add_child(mesh)
	return root

func build(dims,style=0,doors=[Vector2i(dims.x/2,dims.y-1)]):
	area=dims
	home=14.6*(dims.x+dims.y)/19.0
	camera.size=home
	focus=Vector3.ZERO
	sun.directional_shadow_max_distance=38*home/14.6
	for t in models: models[t].queue_free()
	models.clear()
	for t in scraps: scraps[t].queue_free()
	scraps.clear()
	if shell: shell.queue_free()
	shell=Node3D.new()
	add_child(shell)
	walls.clear()
	var look=LOOKS[style]
	var ground=Node3D.new()
	shell.add_child(ground)
	box(ground,Vector3(0,-0.24,0),Vector3(area.x+.18,.36,area.y+.18),"75473f")
	for x in area.x:
		for y in area.y:
			box(ground,world(Vector2i(x,y))-Vector3.UP*.05,Vector3(.99,.1,.99),"218e90" if Vector2i(x,y) in doors else look[0][(x+2*y)%3])
	bake(ground)
	for i in 4:
		var wall=Node3D.new()
		shell.add_child(wall)
		walls.append(wall)
		wall.rotation.y=i*PI/2
		var length=area.x if i%2==0 else area.y
		var z=-(area.y if i%2==0 else area.x)/2.0-.05
		box(wall,Vector3(0,.96,z),Vector3(length,1.92,.1),look[1])
		for h in [.12,1.89]:
			box(wall,Vector3(0,h,z+.06),Vector3(length,.14,.14),INK)
		for j in length:
			var x=j-length*.5+.5
			box(wall,Vector3(x,1.1,z+.07),Vector3(.88,1.23,.08),INK)
			if j%3==0:
				box(wall,Vector3(x,1.1,z+.13),Vector3(.73,1,.04),look[2])
				for k in 3:
					box(wall,Vector3(x,.87+k*.21,z+.17),Vector3(.48-k*.1,.11,.04),MILK)
			else:
				for dx in [-.2,.2]:
					for h in [.82,1.38]:
						box(wall,Vector3(x+dx,h,z+.12),Vector3(.35,.5,.04),"8ed7e6")
		bake(wall)
	orbit()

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
	sun.rotation_degrees=Vector3(-58,-28,0)
	sun.light_energy=.52
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=38
	add_child(sun)
	marker=box(self,Vector3.ZERO,Vector3(.98,.025,.98),LIGHT)
	build(area)

func orbit():
	camera.position=focus+Vector3.UP*.6+Vector3(sin(angle)*16,lerpf(5,14,smoothstep(2.4,6,camera.size)),cos(angle)*16)
	camera.look_at(focus+Vector3.UP*.6)
	for wall in walls:
		wall.visible=wall.basis.z.dot(camera.basis.z)>.01

func pick(mouse,objects):
	var ray=camera.project_ray_normal(mouse)
	var start=camera.project_ray_origin(mouse)
	var p=Plane(Vector3.UP,0).intersects_ray(start,ray)
	var tile=Vector2i(floor(p.x+area.x/2.0),floor(p.z+area.y/2.0))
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
		box(root,Vector3(0,.42,0),Vector3(.67,.84,.83),accent)
		box(root,Vector3(0,1.18,-.29),Vector3(.69,.8,.44),INK)
		box(root,Vector3(0,1.18,-.06),Vector3(.55,.45,.04),LIGHT if not o.broken else INK)
		box(root,Vector3(0,1.56,-.19),Vector3(.76,.17,.53),accent)
		box(root,Vector3(0,.86,.15),Vector3(.72,.09,.68),INK)
		for j in 3:
			box(root,Vector3((j%3-1)*.19,.94,.34-.2*int(j/3)),Vector3(.08,.08,.08),MILK if j%2 else accent)
		root.set_meta("height",1.65)
		var title=o.get("name","Arcade")
		if title in ["Sega Out Run","Sega Virtua Racing","Namco Ridge Racer","Sega Daytona USA"]:
			dial(root,0,1.02,.34,.145,.06,INK)
			dial(root,0,1.02,.38,.055,.04,accent)
		else:
			box(root,Vector3(-.22,1,.23),Vector3(.035,.21,.035),MILK)
			dial(root,-.22,1.11,.23,.055,.085,"d32b34")
		if not o.broken:
			box(root,Vector3(0,1.18,-.032),Vector3(.54,.44,.016),"141b32")
			for i in 8:
				box(root,Vector3((i%4-1.5)*.104,1.28-.083*int(i/4),-.019),Vector3(.063,.032,.008),accent)
			box(root,Vector3(0,1.03,-.019),Vector3(.13,.025,.008),MILK)
	else:
		box(root,Vector3(0,.29,0),Vector3(.75,.58,.65),"845043")
		box(root,Vector3(0,.6,0),Vector3(.88,.08,.78),MILK)
		box(root,Vector3(0,.43,.33),Vector3(.45,.13,.025),accent)
		if o.get("name","").begins_with("Amstrad CPC"):
			cpc(root,o.name.ends_with("464"),o.broken)
		else:
			display_item(root,kind,o.get("name",["Sinclair ZX81","Sinclair ZX Spectrum","Commodore 64"][o.level]),accent,o.broken)
	if o.has("name"):
		var plate=Label3D.new()
		plate.text=o.name
		plate.font_size=32
		plate.pixel_size=.0008
		plate.outline_size=5
		plate.position=Vector3(0,.43,.347)
		if kind=="Arcade": plate.position=Vector3(0,1.56,.082)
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
	marker.visible=Rect2i(Vector2i.ZERO,area).has_point(t)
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
	surface.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.albedo_texture=BOOT[title]
	surface.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	glass.material_override=surface
	glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glass)
	glass.position=at

func dial(root,x,y,z,r,h,color,flat=false):
	var wheel=MeshInstance3D.new()
	var disc=CylinderMesh.new()
	disc.top_radius=r
	disc.bottom_radius=r
	disc.height=h
	disc.radial_segments=24
	wheel.mesh=disc
	var surface=StandardMaterial3D.new()
	surface.albedo_color=Color(color)
	wheel.material_override=surface
	root.add_child(wheel)
	wheel.position=Vector3(x,y,z)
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
			box(root,Vector3(-.295+.077*i,.95,.266),Vector3(.077,.426,.011),black if broken else ["eeeeee","e9d963","54d7d1","5ac070","c863a4","db5855","4257ba"][i])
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
