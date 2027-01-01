extends Node2D

const ITEMS = ["Computer", "Arcade", "Plant", "Bench"]
const COST = [90,150,15,25,110,60]
const SIZES = [Vector2i(12,7),Vector2i(16,10),Vector2i(20,13)]
var area = SIZES[0]
var DOOR = Vector2i(6,6)    # Middle of the front wall, set by enter_site.
var doors = [DOOR]          # Larger buildings have two or three door tiles.
const Plan=preload("res://Plan.gd")
const Style=preload("res://Style.gd")
var plan             # Floor plan of the current building.
var plans=[null,null,null]
var plan_seed=0      # 0 gives plain rectangles, any other number its own outlines.
const PLACING = [0,1,2,3,7,8]    # 7 is the café, 8 the radio speaker.
var save_path = "user://estate.save"
const DATA=preload("res://Collection.gd").DATA
const GAMES=preload("res://games/Index.gd")
var best={}          # Highest score in each mini-game.
const FACTS=preload("res://Facts.gd").MORE
var room=preload("res://Gallery.gd").new()
var beginner=true
var turn=0
var chosen={}

var tier = 0
var challenge = ""
var remaining = 0.0
var misses = 0
var beat = 0.0
var sequence = []
var answer = ""
var round_index = 0
var board: GridContainer
var clock: Label

var tiles = {}
var guests = []
var funds = 1500
var sites = []
var site = 0
const SITES = ["Market Street", "Station Works", "Riverside Hall"]
const PRICES = [0,1200,3200]
const NAMES = [
	["Sinclair ZX81","Sinclair ZX Spectrum","Commodore 64"],
	["Computer Space","Pong","Space Invaders"],
	["Plant"],["Bench"],["Coffee & snacks","Coffee bar","Museum café"],
	["Radio speaker"]]
const HISTORY = [
	["1981  /  Sinclair Research\nThe ZX81 shipped with just 1 KB of RAM.",
	"1982  /  Sinclair Research\nThe ZX Spectrum brought colour graphics to the\nrange, with 16 KB and 48 KB RAM models.",
	"1982  /  Commodore International\nThe Commodore 64 featured the SID sound chip\nand 64 KB of RAM."],
	["1971  /  Nutting Associates\nNolan Bushnell and Ted Dabney designed Computer\nSpace, an early commercial arcade video game.",
	"1972  /  Atari\nAllan Alcorn designed Pong. An early prototype\nwas tested at Andy Capp’s Tavern in California.",
	"1978  /  Taito\nTomohiro Nishikado designed Space Invaders,\nwhich debuted in Japanese arcades in 1978."]]
const COFFEE = "1991  •  University of Cambridge\nA camera watched the Trojan Room coffee pot so\nresearchers could check it before walking over.\nThe camera went online in 1993."
var elapsed = 0.0
var visits = 0
var arrival = 0.0
var speed = 1
var tool = -1
var moving = null
var hover = Vector2i(-1,-1)
var status = Label.new()
var hint = Label.new()
var popup = PanelContainer.new()
var menu = VBoxContainer.new()
var shots = 0
var lesson = 0
var rng_target = 0

func button(parent, title, action):
	var b = Button.new()
	b.text = title
	b.custom_minimum_size = Vector2(78,42)
	b.pressed.connect(sound.cue.bind("click"))
	b.pressed.connect(action)
	b.focus_mode = Control.FOCUS_NONE
	Style.button(b)
	parent.add_child(b)
	return b

var sound=preload("res://Sound.gd").new()
var audio_button: Button

func _ready():
	add_child(sound)
	add_child(room)
	if get_tree().root.has_meta("shape"):
		plan_seed=get_tree().root.get_meta("shape")
		get_tree().root.remove_meta("shape")
	enter_site(0)
	popup.visibility_changed.connect(func(): challenge="")
	popup.visibility_changed.connect(func(): cheats.close_bar())
	sites.append(tiles)
	build_bar()
	dock = HBoxContainer.new()
	add_child(dock)
	dock.position = Vector2(18,698)
	dock.add_theme_constant_override("separation",7)
	Style.button(button(dock,"＋ Build catalogue",func(): catalogue(0)),true)
	button(dock,"Facilities",func(): catalogue(8))
	button(dock,"Building works",works.open)
	gap(dock)
	button(dock,"Move",func(): select(4))
	button(dock,"Rotate",func(): select(6))
	button(dock,"Sell",func(): select(5))
	button(dock,"View ↻",func(): room.angle+=PI/2; room.orbit())
	gap(dock)
	if get_tree().root.has_meta("challenge"):
		beginner=false
		get_tree().root.remove_meta("challenge")
	button(dock,"Office",func(): folder.open("Overview"))
	button(dock,"Premises",premises)
	gap(dock)
	var difficulty=button(dock,"Beginner" if beginner else "Challenge",func(): pass)
	difficulty.tooltip_text="Click to switch between Beginner and Challenge"
	difficulty.pressed.connect(func():
		beginner=not beginner
		difficulty.text="Beginner" if beginner else "Challenge")
	button(dock,"Menu",pause_menu)
	audio_button=button(dock,"Muted" if sound.muted else "Audio",audio_menu)
	audio_button.tooltip_text="Volume controls   •   M to mute"
	var rights=Label.new()
	rights.text="Copyright notice   •   All third-party names, trademarks and copyrights belong to their respective owners. Historical references imply no affiliation or endorsement."
	rights.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	rights.add_theme_font_size_override("font_size",11)
	rights.modulate=Style.SOFT
	rights.position=Vector2(0,748)
	rights.size.x=1366
	add_child(rights)
	add_child(hint)
	hint.position = Vector2(0,652)
	hint.size.x = 1366
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.modulate = Color("e6c88f")
	hint.add_theme_constant_override("outline_size",7)
	hint.add_theme_color_override("font_outline_color",Color(0,0,0,.75))
	select(-1)
	build_hud()
	var shade=ColorRect.new()
	shade.size=Vector2(1366,768)
	shade.color=Color(0,0,0,.5)
	add_child(shade)
	add_child(popup)
	popup.visibility_changed.connect(func(): shade.visible=popup.visible)
	var panel = Style.panel()
	popup.add_theme_stylebox_override("panel",panel)
	popup_style=panel
	popup.add_child(menu)
	menu.minimum_size_changed.connect(fit_menu.call_deferred)
	popup.hide()
	if get_tree().root.has_meta("continue"):
		get_tree().root.remove_meta("continue")
		load_game()

func gap(parent):
	var space=Control.new()
	space.custom_minimum_size.x=8
	parent.add_child(space)

var figures={}
var dock: HBoxContainer
var speeds=[]

func build_bar():
	for band in [[0,68,1],[688,80,0]]:
		var strip=Panel.new()
		strip.position=Vector2(-4,band[0]-(6 if band[2] else 0))
		strip.size=Vector2(1374,band[1]+6)
		strip.add_theme_stylebox_override("panel",Style.box(Style.PANEL,0,0,Color(Style.BRASS,.5),14))
		strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_child(strip)
	status.position=Vector2(20,6)
	Style.title(status,23)
	add_child(status)
	ledger.position=Vector2(21,39)
	ledger.add_theme_font_size_override("font_size",13)
	add_child(ledger)
	var row=HBoxContainer.new()
	row.position=Vector2(330,8)
	row.add_theme_constant_override("separation",26)
	add_child(row)
	for name_ in ["Funds","Today","Time","Visitors","Bills due","Upkeep"]:
		var column=VBoxContainer.new()
		column.add_theme_constant_override("separation",-3)
		column.custom_minimum_size.x={"Upkeep":128,"Time":104}.get(name_,76)
		row.add_child(column)
		var caption=Label.new()
		caption.text=name_.to_upper()
		caption.add_theme_font_size_override("font_size",11)
		caption.add_theme_color_override("font_color",Style.SOFT)
		column.add_child(caption)
		var value=Label.new()
		value.add_theme_font_size_override("font_size",19 if name_!="Upkeep" else 15)
		value.add_theme_color_override("font_color",Style.TEXT)
		column.add_child(value)
		figures[name_]=value
	var keys=HBoxContainer.new()
	keys.position=Vector2(1108,12)
	keys.add_theme_constant_override("separation",4)
	add_child(keys)
	for n in [0,1,2,4]:
		var b=button(keys,"❚❚" if n==0 else str(n)+"×",func(): speed=n)
		b.custom_minimum_size=Vector2(57,42)
		b.tooltip_text="Pause" if n==0 else "Play at %d× speed"%n
		speeds.append([n,b])

var shown_speed=-1

func update_bar():
	var costs=bills()
	status.text=SITES[site]
	ledger.text="Closed for works, "+works.status() if works.job.size() else "Ticket £%d   •   %s"%[ticket,"advertising today" if campaign else "%d tiles"%plan.cells.size()]
	ledger.modulate=Style.SOFT
	if debt_days>0:
		ledger.text="Debt warning %d of %d"%[debt_days,DEBT_LIMIT]
		ledger.modulate=Color("ff8d72")
	elif works.job.size(): ledger.modulate=Color("f0b45c")
	figures["Funds"].text=folder.money(funds)
	figures["Funds"].modulate=Color("ff8d72") if funds<0 else Color.WHITE
	figures["Today"].text="+£%d"%revenue
	figures["Time"].text="Day %d   %02d:%02d"%[day(),9+int(fmod(elapsed,60)/7.5),int(elapsed*8)%60]
	figures["Visitors"].text=str(day_visits)
	figures["Bills due"].text="£%d"%(costs[0]+costs[1]+costs[2]+(18 if campaign else 0))
	var faults=tiles.values().filter(func(o): return o.broken).size()
	figures["Upkeep"].text="%d litter  •  %d fault%s"%[litter[site].size(),faults,"" if faults==1 else "s"]
	figures["Upkeep"].modulate=Color("ffb38a") if faults or litter[site].size()>3 else Color.WHITE
	if shown_speed!=speed:
		shown_speed=speed
		for pair in speeds: Style.button(pair[1],pair[0]==speed)

func graphics_menu():
	show_menu("Graphics")
	reading("Detailed needs a dedicated graphics card for the largest building. If the\ngame feels slow, choose a lower setting." if room.detailed() else "This computer is using the basic renderer, so some lighting effects are off.")
	for i in room.LEVELS.size():
		Style.button(button(menu,room.LEVELS[i],func():
			room.set_quality(i)
			graphics_menu()),room.quality==i)

func pause_menu():
	show_menu("Menu")
	button(menu,"Load museum",confirm_load)
	button(menu,"Graphics",graphics_menu)
	button(menu,"Save museum",func():
		save_game()
		popup.hide())
	button(menu,"Save and return to start screen",func():
		save_game()
		get_tree().change_scene_to_file("res://Start.tscn"))
	button(menu,"Return to start screen without saving",func(): get_tree().change_scene_to_file("res://Start.tscn"))
	button(menu,"Quit without saving",func(): get_tree().quit())

func select(n):
	stored_index=-1
	tier=0
	chosen={}
	turn=0
	tool=n
	moving=null
	hint.text=["Place computer","Place arcade","Place plant","Place bench","Pick an item to move","Sell for half price","Click an item to rotate","Q/E orbit   •   WASD pan   •   Wheel zoom   •   R rotate   •   Home reset"][n]
	if n>=0: hint.text+="    •    Esc to cancel"

func _process(dt):
	if challenge!="": tick_game(dt)
	if not popup.visible and not cheats.typing():
		var dx=int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A))
		var dz=int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W))
		room.angle+=(int(Input.is_key_pressed(KEY_E))-int(Input.is_key_pressed(KEY_Q)))*dt*1.6
		room.focus=(room.focus+Vector3(dx,0,dz).rotated(Vector3.UP,room.angle)*dt*5).clamp(Vector3(-area.x/2.0-4,0,-area.y/2.0-4),Vector3(area.x/2.0+4,.6,area.y/2.0+.5))
		room.orbit()
	if works.active: hover=Vector2i(-99,-99)
	elif not popup.visible:
		hover=room.pick(get_global_mouse_position(),tool in [-1,4,5,6] and moving==null)
	if not popup.visible and speed>0 and not works.active:
		simulate(dt*speed)
	update_hud()
	update_bar()
	room.rubbish(litter[site])
	room.sync(tiles,guests,hover)
	var pending=null
	if not popup.visible and hover not in doors and not tiles.has(hover) and plan.has(hover):
		if moving!=null:
			pending=tiles[moving]
		elif tool in PLACING:
			pending={"id":placing_id(),"level":tier,"broken":false}
			pending.merge(chosen)
	if pending!=null and not fits(hover,pending,turn,moving): pending=null
	room.preview(pending,hover,turn)
	if not popup.visible and tool==-1 and not works.active:
		hover=anchor(hover)
		if tiles.has(hover):
			var o=tiles[hover]
			hint.text=o.get("name",NAMES[o.id][o.level])+("   •   Repair required" if o.broken else "   •   R to rotate")
		elif hint.text.ends_with("rotate") or hint.text.ends_with("required"): select(-1)

var staff=[false,false]
var litter=[{}, {}, {}]
var payroll=[0.0,0.0]
var service=[0.0,0.0]
var revenue=0
const DEBT_LIMIT=3
var debt_days=0
var bankrupt=false
var day_visits=0
var report="No completed days yet."
var ledger=Label.new()

func day():
	return 1+int(elapsed/60)

func bills():
	var rent=0
	var power=0
	var difficulty=mini(10,int((day()-1)/2))
	for i in [site]:
		# The base rent covers the original floor space.
		rent+=[8,28,55][i]+difficulty*2+maxi(0,(plan.cells.size()-SIZES[i].x*SIZES[i].y*6/5)/5)
		for o in sites[i].values():
			power+=1
			if o.id<2 or o.id==4:
				power+=o.level+1+difficulty/3
				if o.id==4: power+=2
	return [rent,power,ceili(payroll[0]+payroll[1])]

func earn(amount):
	funds+=amount
	revenue+=amount

func breakdown():
	var extra=revenue-receipts[0]-receipts[1]-receipts[2]
	return "Tickets £%d   •   Exhibits £%d   •   Café £%d   •   Prizes/other £%d"%[receipts[0],receipts[1],receipts[2],extra]

func debt_warning():
	return "Negative closes: %d of %d. Close at £0 or more to reset."%[debt_days,DEBT_LIMIT]

func close_day():
	if bankrupt: return
	guests.clear()
	var booking=events.settle()
	var costs=bills()
	var advertising=18 if campaign else 0
	var total=costs[0]+costs[1]+costs[2]+advertising
	var licence=""
	var licence_paid=0
	if licence_until==day():
		if licence_renew and funds-total>=LICENCE_COST:
			total+=LICENCE_COST
			licence_paid=LICENCE_COST
			licence_until+=LICENCE_DAYS
			licence="\nMusic licence renewed   £%d"%LICENCE_COST
		else: licence="\nMusic licence expired today. The radio goes off."
	funds-=total
	debt_days=debt_days+1 if funds<0 else 0
	bankrupt=debt_days>=DEBT_LIMIT
	report="Day %d   •   %d guests   •   £%d takings\nRent £%d     Power £%d     Wages £%d\nOperating result %s     Balance %s"%[day(),day_visits,revenue,costs[0],costs[1],costs[2],folder.money(revenue-total),folder.money(funds)]
	report+="\nRating   "+ratings.summary()+"\n"+breakdown()+"\nAdvertising £%d"%advertising+licence+booking
	history.push_front("Day %d     %d visitors     £%d net"%[day(),day_visits,revenue-total])
	if history.size()>5: history.pop_back()
	folder.record(costs,advertising,licence_paid,total)
	campaign=false
	receipts=[0,0,0]
	payroll=[0.0,0.0]
	revenue=0
	day_visits=0
	sound.cue("loss" if bankrupt else "closing")
	if bankrupt:
		show_menu("Bankrupt   /   Game over")
		var summary=Label.new()
		summary.text=report+"\n\nThe museum closed below £0 for three consecutive days."
		menu.add_child(summary)
		menu.get_child(1).hide()
		button(menu,"New museum",func():
			get_tree().root.set_meta("shape",randi())
			get_tree().reload_current_scene())
		if FileAccess.file_exists(save_path): button(menu,"Load last save",load_game)
		return
	sheet.extra=licence+booking
	sheet.star=sheet.best()
	sheet.show()
	for o in tiles.values(): o.erase("today")

func office():
	folder.open()

func maintain(dt):
	for i in 2:
		if not staff[i]: continue
		payroll[i]+=dt*[10,18][i]/60.0
		service[i]+=dt
		if service[i]<[4,8][i]: continue
		service[i]=0
		for j in sites.size():
			if i==0 and not litter[j].is_empty():
				litter[j].erase(litter[j].keys()[0])
				break
			if i==1:
				var broken=sites[j].values().filter(func(o): return o.broken)
				if broken.size():
					broken[0].broken=false
					sound.cue("fixed")
					broken[0].uses=0
					break

const STEPS=[Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP,Vector2i.LEFT]

func blocked(skip=null):
	var taken={}
	for t in tiles:
		for cell in footprint(t,tiles[t],tiles[t].get("turn",0)): taken[cell]=true
	for g in guests:
		if g!=skip:
			taken[g.cell]=true
			taken[g.next]=true
	return taken

func stops(t):
	if not tiles.has(t): return []
	var o=tiles[t]
	var facing=o.get("turn",0)
	var cells=footprint(t,o,facing)
	var result=[]
	for cell in [cells.back(),t]:
		for offset in [0,1,3,2]:
			var dest=cell+STEPS[(facing+offset)%4]
			if not cells.has(dest) and dest not in doors and plan.passable(cell,dest): result.append(dest)
	return result

func route(start,ends,taken):
	var queue=[start]
	var parent={start:start}
	var steps=STEPS.duplicate()
	steps.shuffle()
	for cell in queue:
		if ends.has(cell):
			var path=[cell]
			while path.front()!=start: path.push_front(parent[path.front()])
			return path
		for d in steps:
			var next=cell+d
			if parent.has(next) or taken.has(next) or not plan.passable(cell,next): continue
			parent[next]=cell
			queue.append(next)
	return []

func admit(visit={}):
	# An empty visit is a walk-in group. Bookings pass their own details.
	if works.job.size(): return false
	var taken=blocked()
	var free=doors.filter(func(d): return not taken.has(d))
	if free.is_empty(): return false
	var way_in=free.pick_random()
	var choices=tiles.keys()
	choices.shuffle()
	var likes=visit.get("likes",[])
	if likes.size():
		var liked=choices.filter(func(t): return tiles[t].id<2 and events.kind_of(tiles[t]) in likes)
		choices=liked+choices.filter(func(t): return t not in liked)
	for t in choices:
		if tiles[t].id>=2 or tiles[t].broken: continue
		var path=route(way_in,stops(t),taken)
		if path.size()<2: continue
		var party=visit.get("party",[1,1,1,2,3,4].pick_random())
		var guest={"dest":t,"age":0.0,"party":party,"cell":way_in,"next":path[1],"phase":0.0,"wait":0.0,"exit":false,"tours":site+1,"pace":randf_range(1.6,2.2)*(1+.25*site),"jam":0.0}
		if visit.has("event"): guest.event=visit.event
		guests.append(guest)
		visits+=party
		day_visits+=party
		var entry=visit.get("price",ticket)*party
		earn(entry)
		receipts[0]+=entry
		events.income(guest,entry)
		for item in tiles.values():
			if item.id==4:
				var sale=party*[1,3,6][item.level]*visit.get("cafe",1)
				earn(sale)
				receipts[2]+=sale
				events.income(guest,sale)
		if visit.is_empty(): arrival=interval()
		return true
	return false

func walk(g,dt):
	g.age+=dt
	if g.cell!=g.next:
		g.phase+=dt*g.pace
		if g.phase<1: return
		g.cell=g.next
		g.phase=0.0
	if g.wait>0:
		g.wait-=dt
		return
	if not tiles.has(g.dest) or tiles[g.dest].id>=2 or tiles[g.dest].broken: g.exit=true
	if not g.exit and stops(g.dest).has(g.cell):
		var obj=tiles[g.dest]
		var fee=play_fee(obj.id,obj.level)*events.fee(g,obj)
		events.income(g,fee)
		g.seen=true
		earn(fee)
		receipts[1]+=fee
		obj.plays=obj.get("plays",0)+1
		obj.today=obj.get("today",0)+1
		obj.takings=obj.get("takings",0)+fee
		obj.uses+=1
		obj.broken=obj.uses>=maxi(6,16+obj.level*4-day())
		if obj.broken: sound.cue("fault")
		if randf()<minf(.45,.1+.025*day()+.04*g.party)*events.litter(g): litter[site][g.cell]=true
		g.wait=randf_range(1.6,3.6)
		# Groups see more before they leave in the larger buildings.
		g.tours-=1
		var others=tiles.keys().filter(func(t): return t!=g.dest and tiles[t].id<2 and not tiles[t].broken)
		if g.tours>0 and others.size(): g.dest=others.pick_random()
		else: g.exit=true
		return
	if g.exit and g.cell in doors:
		ratings.review(g.has("seen"))
		events.departed(g)
		guests.erase(g)
		return
	var taken=blocked(g)
	var path=route(g.cell,doors if g.exit else stops(g.dest),taken)
	if path.size()>1:
		g.next=path[1]
		g.jam=0.0
	else:
		g.jam+=dt
		if g.jam>2: g.exit=true
		if g.jam>3:
			# Step aside when two groups meet in a narrow passage.
			for step in STEPS:
				var side=g.cell+step
				if plan.passable(g.cell,side) and not taken.has(side):
					g.next=side
					g.jam=0.0
					break
		if g.jam>8: guests.erase(g)

func simulate(dt):
	if bankrupt: return
	maintain(dt)
	works.tick(dt)
	if works.job.is_empty(): events.tick(dt)
	arrival-=dt
	if arrival<=0:
		arrival=.5
		admit()
	for g in guests.duplicate(): walk(g,dt)
	if int((elapsed+dt)/60)>int(elapsed/60): close_day()
	elapsed+=dt

func _input(event):
	# Ctrl+Shift+C, as in The Sims. Ctrl+Alt+C and ` work too.
	if bankrupt or popup.visible or not event is InputEventKey or not event.pressed or event.echo: return
	var combo=event.keycode==KEY_C and event.ctrl_pressed and (event.shift_pressed or event.alt_pressed)
	if combo or event.keycode==KEY_QUOTELEFT:
		cheats.toggle_bar()
		get_viewport().set_input_as_handled()
	elif cheats.typing() and event.keycode==KEY_ESCAPE:
		cheats.close_bar()
		get_viewport().set_input_as_handled()

func _unhandled_input(event):
	if bankrupt: return
	if event.is_action_pressed("ui_cancel"):
		if works.active:
			works.close()
			return
		popup.hide()
		select(-1)
	if popup.visible: return
	if cheats.typing() and event is InputEventKey: return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_F1:
			cheats.menu()
			get_viewport().set_input_as_handled()
			return
		if event.keycode==KEY_M:
			sound.toggle()
			audio_button.text="Muted" if sound.muted else "Audio"
		if event.keycode==KEY_HOME:
			room.focus=room.centre
			room.angle=.57
			room.camera.size=room.home
		if event.keycode==KEY_R:
			if moving!=null or tool in PLACING:
				turn=(turn+1)%4
				hint.text="Facing %d°   •   Click to place   •   R rotate   •   Esc cancel"%(turn*90)
			elif tiles.has(hover): rotate_tile(hover)
	if works.active: works.input(event)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT:
			if works.active: return
			act(room.pick(event.position,tool in [-1,4,5,6] and moving==null))
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			room.camera.size=clampf(room.camera.size+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),1.6,room.home*1.4)

func footprint(t,o,angle):
	var cells=[t]
	if o.get("kind")=="Pinball":
		cells.append(t+[Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP,Vector2i.LEFT][angle%4])
	return cells

func anchor(t):
	if tiles.has(t): return t
	for origin in tiles:
		if t in footprint(origin,tiles[origin],tiles[origin].get("turn",0)): return origin
	return t

func stands(t,o,angle=null):
	# On the floor, clear of the entrance, and not through an inside wall.
	var cells=footprint(t,o,o.get("turn",0) if angle==null else angle)
	if cells.any(func(cell): return cell in doors or not plan.has(cell)): return false
	return cells.size()<2 or not plan.inner.has(Plan.edge(cells[0],cells[1]))

func fits(t,o,angle,ignore=null):
	if not stands(t,o,angle): return false
	for cell in footprint(t,o,angle):
		if guests.any(func(g): return g.cell==cell or g.next==cell): return false
		var owner=anchor(cell)
		if tiles.has(owner) and owner!=ignore: return false
	return true

func rotate_tile(t):
	var next=(tiles[t].get("turn",0)+1)%4
	if fits(t,tiles[t],next,t): tiles[t].turn=next
	else: hint.text="Rotation blocked • Move the table to a clear pair of tiles"

func migrate(floor_tiles,preserve=false):
	# Keep every original anchor reserved when expanding single-tile tables.
	var used=floor_tiles.duplicate()
	var refund=0
	for t in floor_tiles.keys():
		var o=floor_tiles[t]
		if o.get("kind")!="Pinball": continue
		var placed=false
		var candidates=[t]
		for alt in plan.cells:
			if alt not in doors and not used.has(alt): candidates.append(alt)
		for origin in candidates:
			for step in 4:
				var angle=(o.get("turn",0)+step)%4
				var second=footprint(origin,o,angle)[1]
				if used.has(second) or not stands(origin,o,angle): continue
				floor_tiles.erase(t)
				used.erase(t)
				floor_tiles[origin]=o
				used[origin]=o
				used[second]=o
				o.turn=angle
				placed=true
				break
			if placed: break
		if not placed:
			floor_tiles.erase(t)
			used.erase(t)
			if preserve: storage.append(o)
			else: refund+=price_for(o.id,o.level)
	return refund

func act(t):
	if tool==-1 and litter[site].has(t):
		litter[site].erase(t)
		return
	if not plan.has(t) or t in doors: return
	if moving!=null:
		if not fits(t,tiles[moving],turn,moving):
			hint.text="Blocked • Choose clear floor space or press R"
			return
		var moved=tiles[moving]
		tiles.erase(moving)
		sound.cue("place")
		moved.turn=turn
		tiles[t]=moved
		select(-1)
		return
	if tool in PLACING:
		if not fits(t,chosen,turn):
			hint.text="Blocked • Choose clear floor space or press R"
			return
	else: t=anchor(t)
	if tiles.has(t):
		var o=tiles[t]
		if tool==6:
			rotate_tile(t)
			return
		if tool==5:
			funds+=int(price_for(o.id,o.level)/2)
			tiles.erase(t)
			sound.cue("sale")
		elif tool==4:
			moving=t
			turn=o.get("turn",0)
			hint.text="Choose a vacant tile"
			return
		elif tool==-1 and (o.id<2 or o.id>3):
			if o.broken: repair(o,0)
			else: inspect_item(o,t)
		else: return
	elif tool in PLACING:
		var id=placing_id()
		if stored_index>=0:
			var restored=storage.pop_at(stored_index)
			restored.turn=turn
			tiles[t]=restored
			sound.cue("place")
			select(-1)
			return
		if funds<price_for(id,tier):
			hint.text="Insufficient funds"
			return
		funds-=price_for(id,tier)
		tiles[t]={"id":id,"level":tier,"uses":0,"broken":false,"turn":turn}
		tiles[t].merge(chosen)
		sound.cue("place")
	select(-1)

func fit_menu():
	if not popup.visible: return
	popup.size=menu.get_combined_minimum_size()+Vector2(48,48)
	popup.position=((Vector2(1366,768)-popup.size)/2).floor()

var popup_style

func show_menu(title):
	popup.add_theme_stylebox_override("panel",popup_style)
	challenge=""
	for child in menu.get_children():
		menu.remove_child(child)
		child.queue_free()
	var label=Label.new()
	label.text=title
	Style.title(label,21)
	menu.add_child(label)
	var close=button(menu,"Close   ×",popup.hide)
	close.size_flags_horizontal=Control.SIZE_SHRINK_END
	menu.add_theme_constant_override("separation",8)
	popup.position=Vector2(440,96)
	popup.custom_minimum_size.x=426
	popup.show()
	popup.reset_size()
	fit_menu.call_deferred()

func save_game():
	var file=FileAccess.open(save_path,FileAccess.WRITE)
	if not file:
		hint.text="Could not save"
		return
	file.store_var([funds,sites,visits,elapsed,lesson,site,staff,litter,payroll,revenue,day_visits,report,storage,ticket,campaign,receipts,history,debt_days,
		{"licence":licence_until,"renew":licence_renew,"ratings":ratings.save(),"events":events.save(),"records":folder.records,"opening":folder.opening,"best":best,
		"seed":plan_seed,"plans":plans.map(func(p): return p.save() if p else null),"works":works.save()}])
	hint.text="Museum saved locally"

func confirm_load():
	if not FileAccess.file_exists(save_path):
		hint.text="No local save yet"
		return
	show_menu("Replace current museum with saved game?")
	button(menu,"Load museum",load_game)

func load_game():
	var data=FileAccess.open(save_path,FileAccess.READ).get_var()
	bankrupt=false
	debt_days=data[17] if data.size()>17 else 0
	staff=data[6] if data.size()>6 else [false,false]
	litter=data[7] if data.size()>7 else [{},{},{}]
	payroll=data[8] if data.size()>8 else [0.0,0.0]
	revenue=data[9] if data.size()>9 else 0
	day_visits=data[10] if data.size()>10 else 0
	report=data[11] if data.size()>11 else "No completed days yet."
	service=[0.0,0.0]
	storage=data[12] if data.size()>12 else []
	ticket=data[13] if data.size()>13 else 2+data[5]
	campaign=data[14] if data.size()>14 else false
	receipts=data[15] if data.size()>15 else [0,0,0]
	history=data[16] if data.size()>16 else []
	var extra=data[18] if data.size()>18 else {}
	licence_until=extra.get("licence",0)
	licence_renew=extra.get("renew",false)
	ratings.restore(extra.get("ratings",[0.0,0,[]]))
	events.restore(extra.get("events",["",{},0,""]))
	sound.tune(false)
	best=extra.get("best",{})
	folder.records=extra.get("records",[])
	folder.opening=extra.get("opening",data[0])
	funds=data[0]
	sites=data[1]
	# Museums saved before floor plans existed keep their rectangles.
	plan_seed=extra.get("seed",randi())
	plans=[null,null,null]
	if extra.has("plans"): plans=extra.plans.map(func(p): return Plan.restore(p) if p else null)
	else:
		for i in sites.size(): plans[i]=Plan.make(SIZES[i],entrances(i))
	if works.active: works.close()
	enter_site(data[5])
	for floor_tiles in sites: migrate(floor_tiles,true)
	tiles=sites[site]
	works.restore(extra.get("works",{}))
	visits=data[2]
	elapsed=data[3]
	lesson=data[4]
	guests.clear()
	select(-1)
	consolidate()
	store_misfits()
	if storage.size(): hint.text="%d items in storage   •   Open Premises to place them"%storage.size()
	popup.hide()

func details(title):
	var parts=FACTS.get(title,"").split("|")
	if parts.size()<4: return ""
	return "Made by   %s\nInside   %s\n\n•  %s\n•  %s"%[parts[0],parts[1],parts[2],parts[3]]

func reading(words):
	var label=Label.new()
	label.text=words
	label.custom_minimum_size.x=640
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	menu.add_child(label)
	return label

func exhibit_page(id,level,data,category,page):
	show_menu(data.name)
	reading(data.fact+"\n\n"+details(data.name))
	reading("On display: %d     •     Display level %d     •     Earns £%d per group visit"%[displayed(data.name),level+1,play_fee(id,level)]).modulate=Color("9fc9b4")
	button(menu,"Place in the museum   •   £%d"%price_for(id,level),choose.bind(id,level,data)).disabled=funds<price_for(id,level)
	button(menu,"Back to the catalogue",catalogue.bind(category,page))

func inspect_item(o,t):
	if o.id==5:
		radio_menu()
		return
	show_menu(o.get("name",NAMES[o.id][o.level])+"   /   Level "+str(o.level+1))
	var words=COFFEE if o.id==4 else o.get("fact",HISTORY[o.id][o.level])
	if o.has("name") and FACTS.has(o.name): words+="\n\n"+details(o.name)
	elif o.id==0: words+="\n\nBASIC was developed at Dartmouth College in 1964\nby John Kemeny and Thomas Kurtz."
	reading(words)
	if o.id<2:
		reading("On display: %d     •     This unit: %d group visits   /   £%d"%[displayed(item_name(o)),o.get("plays",0),o.get("takings",0)]).modulate=Color("9fc9b4")
	if o.get("kind","Computers" if o.id==0 else "")=="Computers": button(menu,"Museum lesson   /   Learn BASIC",basic)
	if o.id<2: button(menu,"Play   /   "+GAMES.GAMES[GAMES.pick(o,item_name(o))][0],play.bind(o,t))
	if o.id==1 and o.get("kind","Arcade") in ["Arcade","Consoles"]: button(menu,"Quick challenge   /   Star Tap",arcade)
	if o.id==4:
		var rate=Label.new()
		rate.text="Catering income   £%d per visitor"%[1,3,6][o.level]
		menu.add_child(rate)
	if o.level<2:
		var price=[180,420][o.level]
		var detail="   +£2 per play" if o.id!=4 else "   £%d per guest"%[3,6][o.level]
		var upgrade=button(menu,("Upgrade display" if o.has("name") else NAMES[o.id][o.level+1])+"   £"+str(price)+detail,func():
			funds-=price
			o.level+=1
			inspect_item(o,t))
		upgrade.disabled=funds<price
	button(menu,"Examine in 3D",func():
		popup.hide()
		room.focus=room.world(t)
		if o.get("kind")=="Pinball": room.focus+=Vector3.BACK.rotated(Vector3.UP,o.get("turn",0)*PI/2)*.5
		room.focus.y=.23
		room.angle=o.get("turn",0)*PI/2+.18
		room.camera.size=2.9 if o.get("kind")=="Pinball" else 2.3
		room.orbit()
		hint.text="Wheel zoom   •   Q/E orbit   •   Home to return")

func premises():
	show_menu("Property office   /   £%d"%funds)
	var info=Label.new()
	info.text="All %d items move with you and keep their places. Anything that does not\nfit in a smaller building goes into free storage. Only the active site pays rent.\nLarger buildings attract more visitors, and each group sees and spends more."%tiles.size()
	menu.add_child(info)
	for i in SITES.size():
		var price=0 if i<sites.size() else PRICES[i]
		var title=SITES[i]+"   •   %s%d tiles   •   "%["" if plans[i] else "about ",plans[i].cells.size() if plans[i] else SIZES[i].x*SIZES[i].y]+"£%d daily rent   "%([8,28,55][i]+mini(10,int((day()-1)/2))*2)
		title+=("Buy & move £"+str(price)) if price else ("Current" if i==site else "Move here")
		button(menu,title,relocate.bind(i)).disabled=i==site or i>sites.size() or funds<price or works.job.size()>0
	button(menu,"Building works   •   Change the shape, add rooms and walls",works.open)
	if storage.size(): button(menu,"Storage   •   %d items"%storage.size(),store_menu)

func play_fee(id,level):
	# Visitors spend more per exhibit in the grander buildings.
	return id+1+level*2+site*2

func price_for(id,level):
	return COST[id]+[0,180,600][level]

func catalogue(category,page=0):
	select(-1)
	var groups=DATA.keys()+["Facilities"]
	var kind=groups[category]
	show_menu("COLLECTIONS    /    "+kind+"      •      £"+str(funds))
	popup.position=Vector2(145,72)
	var heading=HBoxContainer.new()
	menu.add_child(heading)
	var caption=menu.get_child(0)
	var close=menu.get_child(1)
	caption.reparent(heading)
	close.reparent(heading)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var body=HBoxContainer.new()
	body.add_theme_constant_override("separation",20)
	menu.add_child(body)
	var tabs=GridContainer.new()
	tabs.columns=1
	body.add_child(tabs)
	for i in groups.size():
		var tab=button(tabs,groups[i],catalogue.bind(i))
		tab.custom_minimum_size.x=144
		if i==category:
			tab.add_theme_color_override("font_color",Color("e6c88f"))
			tab.text="▸  "+groups[i]
	var list=DATA.get(kind,["Plant|15|Decor","Bench|25|Seating","Coffee & snacks|110|Upgrade to a café","Radio speaker|60|Plays LTBR.FM live. Needs a music licence."])
	var grid=GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	body.add_child(grid)
	var fact=Label.new()
	fact.text="Click a card to place it, or Info to read more   •   Prices are in-game values"
	fact.modulate=Color("9fc9b4")
	menu.add_child(fact)
	for i in range(page*10,min(list.size(),page*10+10)):
		var parts=list[i].split("|")
		var id=([2,3,4,5][i] if category==8 else (0 if category==0 else 1))
		var level=0 if category==8 else i%3
		var data={} if category==8 else {"kind":kind,"name":parts[0],"fact":parts[1]+"   /   "+kind+"\n"+parts[2]}
		var cost=price_for(id,level)
		var title=parts[0]+"     £"+str(cost)+"\n"+(parts[2] if category==8 else parts[1]+"   •   Display "+str(level+1))
		var item=button(grid,title,choose.bind(id,level,data))
		var count=displayed(parts[0]) if id!=4 else int(has_cafe())
		item.text+="   •   On display: %d"%count
		item.custom_minimum_size=Vector2(414,78)
		item.alignment=HORIZONTAL_ALIGNMENT_LEFT
		item.add_theme_font_size_override("font_size",15)
		if kind=="Pinball": item.text+="   •   1 × 2 tiles"
		item.mouse_entered.connect(func(): fact.text=parts[2])
		if category<8:
			var more=button(item,"Info",exhibit_page.bind(id,level,data,category,page))
			more.custom_minimum_size=Vector2(56,34)
			var badge=more.get_theme_stylebox("normal").duplicate()
			badge.bg_color=Color("5b6069")
			more.add_theme_stylebox_override("normal",badge)
			more.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT,Control.PRESET_MODE_MINSIZE,10)
			more.tooltip_text="Read about this exhibit"
		item.disabled=cost>funds or (id==4 and tiles.values().any(func(o): return o.id==4))
	var nav=HBoxContainer.new()
	menu.add_child(nav)
	button(nav,"Previous",catalogue.bind(category,page-1)).disabled=page==0
	button(nav,"Next",catalogue.bind(category,page+1)).disabled=(page+1)*10>=list.size()
	var label=Label.new()
	label.text="   Page %d / %d     •     %d items     •     UK availability may vary."%[page+1,ceili(list.size()/10.0),list.size()]
	nav.add_child(label)

func placing_id():
	return {7:4,8:5}.get(tool,tool)

func choose(id,level,data):
	select(-1)
	tool={4:7,5:8}.get(id,id)
	chosen=data
	tier=level
	hint.text="Place "+data.get("name",NAMES[id][level])+"   •   R rotate   •   Esc cancel"
	popup.hide()

func play(o,t):
	var id=GAMES.pick(o,item_name(o))
	show_menu(GAMES.GAMES[id][0]+"   /   "+item_name(o))
	var game=load("res://games/%s.gd"%id).new()
	game.easy=beginner
	game.sound=sound
	if id=="Pinball": game.accent=Color(["f16651","3baba8","f4ad41","8460ba"][absi(item_name(o).hash())%4])
	menu.add_child(game)
	var help=Label.new()
	menu.add_child(help)
	var note=func(): help.text="%s\nBest %d     •     %s"%[GAMES.GAMES[id][1],best.get(id,0),
		"Prize already won here today" if o.get("won",0)==day() else "Reach the target for £25, once a day on each exhibit"]
	note.call()
	game.prize.connect(func():
		sound.cue("win")
		if o.get("won",0)!=day():
			o.won=day()
			earn(25)
		note.call())
	game.ended.connect(func(score):
		best[id]=maxi(best.get(id,0),score)
		note.call())
	button(menu,"Back to the exhibit",inspect_item.bind(o,t))

func start_challenge(kind,seconds):
	show_menu(kind)
	challenge=kind
	remaining=seconds*(2.5 if beginner else 1.0)
	misses=0
	round_index=0
	clock=Label.new()
	menu.add_child(clock)

func tick_game(dt):
	remaining-=dt
	if remaining<=0 or misses>=(6 if beginner else 3):
		show_menu("Challenge failed   /   "+("Time expired" if remaining<=0 else "No lives left"))
		return
	clock.text="%.1fs left     •     %d lives"%[remaining,(6 if beginner else 3)-misses]
	if challenge=="Star Tap":
		beat-=dt
		if beat<=0:
			misses+=1
			sound.cue("miss")
			next_star()

func arcade():
	start_challenge("Star Tap",18)
	shots=0
	board=GridContainer.new()
	board.columns=4
	menu.add_child(board)
	for i in 16:
		button(board,"",func(): hit(i))
	next_star()

func next_star():
	rng_target=(rng_target+randi_range(1,15))%16
	beat=(3.5-shots*.18) if beginner else (1.65-shots*.075)
	menu.get_child(0).text="Star Tap   /   %d of %d   •   Hit ★ before it moves"%[shots,6 if beginner else 12]
	for i in 16:
		board.get_child(i).text="★" if i==rng_target else ["✧","✦","·"].pick_random()

func hit(i):
	if challenge!="Star Tap": return
	if i!=rng_target:
		misses+=1
		sound.cue("miss")
		tick_game(0)
		return
	shots+=1
	sound.cue("hit")
	if shots==(6 if beginner else 12):
		earn(25)
		sound.cue("win")
		show_menu("Perfect reflexes!    +£25")
	else: next_star()

func basic():
	start_challenge("BASIC",65)
	var input=LineEdit.new()
	input.placeholder_text="Enter output or command, then press Enter"
	menu.add_child(input)
	input.text_submitted.connect(func(line):
		if challenge!="BASIC": return
		if line.to_upper().strip_edges().replace(" ","")!=answer:
			misses+=1
			sound.cue("miss")
			input.select_all()
			tick_game(0)
			return
		round_index+=1
		input.clear()
		if round_index==(3 if beginner else 4):
			lesson+=1
			earn(30)
			sound.cue("win")
			show_menu("BASIC complete    +£30")
		else: problem())
	problem()
	input.grab_focus()

func problem():
	var a=randi_range(3,9)
	var b=randi_range(2,7)
	var c=randi_range(2,6)
	var questions=[
		["Write a PRINT command to display the word MUSEUM.",'PRINT"MUSEUM"'],
		["Predict the output of PRINT %d + %d * %d"%[a,b,c],str(a+b*c)],
		["What prints?\n10 LET X = %d\n20 LET X = X * %d - %d\n30 PRINT X"%[a,b,c],str(a*b-c)],
		["What prints?\n10 LET S = 0\n20 FOR I = 1 TO %d\n30 LET S = S + I * %d\n40 NEXT I\n50 PRINT S"%[a,b],str(int(a*(a+1)*b/2))]]
	menu.get_child(0).text="BASIC   /   %d of %d\n%s"%[round_index+1,3 if beginner else 4,questions[round_index][0]]
	if beginner: menu.get_child(0).text+="\n"+['Example: PRINT "HELLO"',"Multiply first, then add.","Replace X with the starting value."][round_index]
	answer=questions[round_index][1]

const FAULTS=[
	["No standby LED. Outlet and fuse test good. No 5V rail.","Power supply"],
	["Memory test returns a different bit after writing 0xFF.","RAM"],
	["Boot chime sounds. Picture cuts out when plug moves.","Video cable"],
	["Crashes at high temperature. CPU fan reads 0 RPM.","Cooling fan"],
	["Clock resets whenever mains power is disconnected.","Clock battery"],
	["Disk spins. Read errors vanish with a different lead.","Data cable"]]

func repair(o,_step):
	start_challenge("Repair",30)
	sequence=FAULTS.duplicate()
	sequence.shuffle()
	var grid=GridContainer.new()
	grid.columns=2
	menu.add_child(grid)
	var parts=FAULTS.duplicate()
	parts.shuffle()
	for part in parts:
		button(grid,part[1],func():
			if challenge!="Repair": return
			if part[1]!=sequence[round_index][1]:
				misses+=1
				sound.cue("miss")
				remaining-=4
				tick_game(0)
				return
			round_index+=1
			if round_index==(3 if beginner else 5):
				o.broken=false
				sound.cue("fixed")
				o.uses=0
				show_menu("Diagnostics passed   /   Machine restored")
			else: fault_prompt())
	fault_prompt()

func fault_prompt():
	menu.get_child(0).text="Repair   /   %d of %d    •    Wrong choice costs 4s\n%s"%[round_index+1,3 if beginner else 5,sequence[round_index][0]]

var storage=[]
var stored_index=-1
var ticket=2
var campaign=false
var receipts=[0,0,0]
var history=[]

func item_name(o):
	return o.get("name",NAMES[o.id][o.level])

func displayed(title):
	var count=0
	for item in tiles.values():
		if item_name(item)==title: count+=1
	return count

func appeal():
	var models={}
	var faults=0
	var amenities=0
	for o in tiles.values():
		if o.broken: faults+=1
		elif o.id<2: models[item_name(o)]=true
		else: amenities+=1
	return clampi(45+site*8+mini(36,models.size()*4)+mini(8,amenities*2)+3*themed()-faults*7-litter[site].size()*4,5,100)

func themed():
	# Separate rooms with three or more working exhibits of one kind, up to four.
	if plan.inner.is_empty(): return 0
	var count=0
	for space in plan.rooms():
		var kinds={}
		var shown=0
		for t in tiles:
			if space.has(t) and tiles[t].id<2 and not tiles[t].broken:
				kinds[events.kind_of(tiles[t])]=true
				shown+=1
		if shown>2 and kinds.size()==1: count+=1
	return mini(4,count)

func fair_price():
	return 2+site+appeal()/35.0

func interval(price=ticket):
	var premium=maxf(0,price-fair_price())
	var demand=(.6+appeal()/100.0+site*.15)*(1.45 if campaign else 1.0)*ratings.demand()
	return maxf(1.5,5.0*(1.0+.19*premium*premium)/demand)

func trade():
	folder.open("Prices")

func adjust_ticket(change):
	ticket=clampi(ticket+change,1,12)
	trade()

func consolidate():
	for i in sites.size():
		if i==site: continue
		for t in sites[i]:
			var o=sites[i][t]
			if fits(t,o,o.get("turn",0)) and (o.id!=4 or not has_cafe()):
				tiles[t]=o
			else: storage.append(o)
		sites[i]={}
		litter[i].clear()

func has_cafe():
	return tiles.values().any(func(o): return o.id==4)

func enter_site(i):
	site=i
	area=SIZES[i]
	doors=entrances(i)
	DOOR=doors[0]
	if plans[i]==null: plans[i]=Plan.make(area,doors,plan_seed+i if plan_seed else 0,[0,1,0][i])
	plan=plans[i]
	room.build(area,i,doors,plan)

func entrances(i):
	var middle=Vector2i(SIZES[i].x/2,SIZES[i].y-1)
	return [middle,middle+Vector2i.LEFT,middle+Vector2i.RIGHT].slice(0,i+1)

func store_misfits():
	# A smaller room or a different doorway can leave items with nowhere to stand.
	for t in tiles.keys():
		if stands(t,tiles[t]): continue
		storage.append(tiles[t])
		tiles.erase(t)
	for t in litter[site].keys():
		if t in doors or not plan.has(t): litter[site].erase(t)

func relocate(i):
	if works.job.size() or i==site or i>sites.size() or i>=SITES.size() or i<0: return
	if i==sites.size():
		if funds<PRICES[i]: return
		funds-=PRICES[i]
		sites.append({})
	consolidate()
	sites[site]={}
	sites[i]=tiles
	litter[i]=litter[site]
	litter[site]={}
	enter_site(i)
	store_misfits()
	guests.clear()
	arrival=0
	select(-1)
	popup.hide()
	hint.text="%s   •   %d tiles   •   %d items moved   •   %d in storage"%[SITES[i],plan.cells.size(),tiles.size(),storage.size()]

func store_menu(page=0):
	select(-1)
	show_menu("Collection storage   /   Place at no charge")
	for i in range(page*7,mini(storage.size(),page*7+7)):
		var o=storage[i]
		var b=button(menu,item_name(o)+"   •   Level %d"%[o.level+1],retrieve.bind(i))
		if o.id==4 and has_cafe():
			b.text+="   •   Catering already placed"
			b.disabled=true
	var row=HBoxContainer.new()
	menu.add_child(row)
	button(row,"Previous",store_menu.bind(page-1)).disabled=page==0
	button(row,"Next",store_menu.bind(page+1)).disabled=(page+1)*7>=storage.size()

func retrieve(i):
	if storage[i].id==4 and has_cafe(): return
	var o=storage[i]
	choose(o.id,o.level,o)
	stored_index=i
	turn=o.get("turn",0)

var ratings=preload("res://Ratings.gd").new(self)
var events=preload("res://Events.gd").new(self)
var folder=preload("res://Office.gd").new(self)
var cheats=preload("res://Cheats.gd").new(self)
var works=preload("res://Works.gd").new(self)
var sheet=preload("res://Report.gd").new(self)
const LICENCE_COST=120
const LICENCE_DAYS=30    # One museum year.
var licence_until=0      # Last day covered.
var licence_renew=false
var rating_button: Button
var radio_button: Button
var radio_info: Label
var event_card=PanelContainer.new()
var event_text=Label.new()
var event_choice=HBoxContainer.new()

func build_hud():
	cheats.build_bar()
	works.build_panel()
	rating_button=button(self,"",ratings.menu)
	rating_button.position=Vector2(1118,82)
	rating_button.size=Vector2(230,42)
	rating_button.tooltip_text="Visitor rating   •   Click for details"
	rating_button.add_theme_color_override("font_color",Color("ffcf80"))
	radio_button=button(self,"",radio_menu)
	radio_button.position=Vector2(18,82)
	radio_button.tooltip_text="Live radio from LTBR.FM"
	var style=Style.panel(14)
	event_card.add_theme_stylebox_override("panel",style)
	add_child(event_card)
	var column=VBoxContainer.new()
	event_card.add_child(column)
	event_text.add_theme_font_size_override("font_size",14)
	column.add_child(event_text)
	column.add_child(event_choice)
	button(event_choice,"Accept",events.accept)
	button(event_choice,"Decline",func(): events.offer="")

func update_hud():
	if sound.radio.on and radio_blocker()!="": sound.tune(false)
	rating_button.visible=not works.active
	rating_button.text=ratings.summary()
	radio_button.visible=sound.radio.on
	if sound.radio.on:
		radio_button.text="♪  "+now_playing()
		radio_button.reset_size()
	if is_instance_valid(radio_info): radio_info.text=radio_text()
	place_radio()
	var text=events.status()
	event_card.visible=text!="" and not works.active
	event_choice.visible=events.offer!=""
	if event_text.text!=text or event_card.size.x+event_card.position.x!=1348:
		event_text.text=text
		event_card.reset_size()
		event_card.position=Vector2(1348-event_card.size.x,134)

func has_speaker():
	return tiles.values().any(func(o): return o.id==5)

func licensed():
	return licence_until>=day()

func licence_text():
	return "Licence covers %d more days"%(licence_until-day()+1) if licensed() else "No music licence"

func radio_blocker():
	if not has_speaker(): return "Place a radio speaker from Facilities first."
	if not licensed(): return "The museum needs a music licence to play the radio."
	return "The museum has closed." if bankrupt else ""

func place_radio():
	# Louder and wider as the camera nears a speaker, never fully silent.
	if not sound.radio.on: return
	var best=0.0
	var side=0.0
	for t in tiles:
		if tiles[t].id!=5: continue
		var away=room.world(t)-room.focus
		var near=1/(1+Vector2(away.x,away.z).length()*.16)
		if near<=best: continue
		best=near
		side=clampf(away.dot(room.camera.basis.x)/8.0,-1,1)*.7
	sound.hear_from(clampf(best*lerpf(1.0,.7,clampf(room.camera.size/20,0,1)),.2,1),side)

func now_playing():
	var title=sound.radio.hearing()
	var state=sound.radio.state()
	return sound.radio.CREDIT+"   •   "+(state if state!="Live" else title if title!="" else "Live from London")

func radio_text():
	var text=now_playing()
	var show=sound.radio.presenter()
	if sound.radio.on and show!="": text+="\n"+show
	var reason=radio_blocker()
	text+="\n\n"+licence_text()
	if reason!="": text+="\n"+reason
	return text

func radio_menu():
	show_menu("Museum radio   /   "+sound.radio.CREDIT)
	radio_info=Label.new()
	radio_info.text=radio_text()
	menu.add_child(radio_info)
	var power=button(menu,"Turn radio off" if sound.radio.on else "Turn radio on",func():
		sound.tune(not sound.radio.on)
		radio_menu())
	power.disabled=not sound.radio.on and radio_blocker()!=""
	volume_row("Radio")
	if not licensed():
		button(menu,"Buy annual music licence   •   £%d for %d days"%[LICENCE_COST,LICENCE_DAYS],func():
			funds-=LICENCE_COST
			licence_until=day()+LICENCE_DAYS-1
			radio_menu()).disabled=funds<LICENCE_COST
	button(menu,"Auto-renew licence:   "+("On" if licence_renew else "Off"),func():
		licence_renew=not licence_renew
		radio_menu())
	button(menu,"Open www.ltbr.fm in your browser",func(): OS.shell_open(sound.radio.LINK))
	var note=Label.new()
	note.text="Live radio by LTBR.FM, London Tower Block Radio. Uses about 58 MB an hour.\nThe licence is game money for the museum. The station is free."
	note.add_theme_font_size_override("font_size",13)
	note.modulate=Style.SOFT
	menu.add_child(note)

func volume_row(channel):
	var row=HBoxContainer.new()
	menu.add_child(row)
	var label=Label.new()
	label.custom_minimum_size.x=135
	label.text="%s   %d%%"%[channel,roundi(sound.levels[channel]*100)]
	row.add_child(label)
	var slider=HSlider.new()
	slider.custom_minimum_size=Vector2(240,42)
	slider.value=roundi(sound.levels[channel]*100)
	row.add_child(slider)
	slider.value_changed.connect(func(value):
		sound.levels[channel]=value/100.0
		label.text="%s   %d%%"%[channel,value]
		sound.mix()
		sound.save_settings())

func audio_menu():
	show_menu("Audio   /   "+("LTBR.FM" if sound.radio.on else "After Hours"))
	for channel in sound.levels: volume_row(channel)
	button(menu,"Unmute all" if sound.muted else "Mute all",func():
		sound.toggle()
		audio_button.text="Muted" if sound.muted else "Audio"
		audio_menu())
	button(menu,"Museum radio   •   LTBR.FM live",radio_menu)
