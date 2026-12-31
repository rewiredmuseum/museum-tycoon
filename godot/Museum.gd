extends Node2D

const ITEMS = ["Computer", "Arcade", "Plant", "Bench"]
const COST = [90,150,15,25,110]
const DOOR = Vector2i(6,6)
const SAVE = "user://estate.save"
const DATA=preload("res://Collection.gd").DATA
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
	["Plant"],["Bench"],["Coffee & snacks","Coffee bar","Museum café"]]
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
	b.pressed.connect(action)
	b.focus_mode = Control.FOCUS_NONE
	for state in ["normal","hover","pressed"]:
		var style = StyleBoxFlat.new()
		style.bg_color = Color("294455") if state=="normal" else Color("116c70")
		style.set_corner_radius_all(7)
		style.content_margin_left = 13
		style.content_margin_right = 13
		b.add_theme_stylebox_override(state,style)
	parent.add_child(b)
	return b

func _ready():
	add_child(room)
	popup.visibility_changed.connect(func(): challenge="")
	sites.append(tiles)
	for band in [Vector2(0,70),Vector2(650,118)]:
		var bg=ColorRect.new()
		bg.position.y=band.x
		bg.size=Vector2(1366,band.y)
		bg.color=Color("102130")
		add_child(bg)
	var bar = HBoxContainer.new()
	add_child(bar)
	bar.position = Vector2(40,15)
	bar.add_child(status)
	status.custom_minimum_size.x = 880
	status.add_theme_font_size_override("font_size",20)
	status.modulate = Color("81edd6")
	for n in [0,1,2,4]:
		button(bar,"Pause" if n==0 else str(n)+"×",func(): speed=n)
	var dock = HBoxContainer.new()
	add_child(dock)
	dock.position = Vector2(119,696)
	dock.add_theme_constant_override("separation",9)
	button(dock,"＋ Build catalogue",func(): catalogue(0))
	button(dock,"Facilities",func(): catalogue(8))
	button(dock,"Rotate",func(): select(6))
	button(dock,"View ↻",func(): room.angle+=PI/2; room.orbit())
	var difficulty=button(dock,"Beginner",func(): pass)
	difficulty.tooltip_text="Click to switch between Beginner and Challenge"
	difficulty.pressed.connect(func():
		beginner=not beginner
		difficulty.text="Beginner" if beginner else "Challenge")
	button(dock,"Premises",premises)
	button(dock,"Move",func(): select(4))
	button(dock,"Sell",func(): select(5))
	button(dock,"Save",save_game)
	button(dock,"Load",func(): confirm_load())
	var rights=Label.new()
	rights.text="Copyright notice   •   All third-party names, trademarks and copyrights belong to their respective owners. Historical references imply no affiliation or endorsement."
	rights.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	rights.add_theme_font_size_override("font_size",12)
	rights.modulate=Color("b6c8d3")
	rights.position=Vector2(0,749)
	rights.size.x=1366
	add_child(rights)
	add_child(hint)
	hint.position = Vector2(0,660)
	hint.size.x = 1366
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.modulate = Color("ffcf80")
	select(-1)
	var shade=ColorRect.new()
	shade.size=Vector2(1366,768)
	shade.color=Color("07182988")
	add_child(shade)
	add_child(popup)
	popup.visibility_changed.connect(func(): shade.visible=popup.visible)
	var panel = StyleBoxFlat.new()
	panel.bg_color = Color("142735")
	panel.set_corner_radius_all(14)
	panel.set_content_margin_all(24)
	popup.add_theme_stylebox_override("panel",panel)
	popup.add_child(menu)
	popup.hide()

func select(n):
	tier=0
	chosen={}
	turn=0
	tool=n
	moving=null
	hint.text=["Place computer","Place arcade","Place plant","Place bench","Pick an item to move","Sell for half price","Click an item to rotate","Q/E orbit   •   WASD pan   •   Wheel zoom   •   R rotate   •   Home reset"][n]
	if n>=0: hint.text+="    •    Esc to cancel"

func _process(dt):
	if challenge!="": tick_game(dt)
	if not popup.visible:
		var dx=int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A))
		var dz=int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W))
		room.angle+=(int(Input.is_key_pressed(KEY_E))-int(Input.is_key_pressed(KEY_Q)))*dt*1.6
		room.focus=(room.focus+Vector3(dx,0,dz).rotated(Vector3.UP,room.angle)*dt*5).clamp(Vector3(-6,0,-4),Vector3(6,0,4))
		room.orbit()
		hover=room.pick(get_global_mouse_position(),tool in [-1,4,5,6] and moving==null)
	if not popup.visible and speed>0:
		simulate(dt*speed)
	status.text="RE:WIRED   /   %s    £%d       •       DAY %d       •       %d VISITS       •       %s"%[SITES[site],funds,1+int(elapsed/60),visits,"PAUSED" if speed==0 else str(speed)+"×"]
	room.sync(tiles,guests,hover)
	var pending=null
	if not popup.visible and hover!=DOOR and not tiles.has(hover) and Rect2i(0,0,12,7).has_point(hover):
		if moving!=null:
			pending=tiles[moving]
		elif tool in [0,1,2,3,7]:
			pending={"id":4 if tool==7 else tool,"level":tier,"broken":false}
			pending.merge(chosen)
	if pending!=null and not fits(hover,pending,turn,moving): pending=null
	room.preview(pending,hover,turn)
	if not popup.visible and tool==-1:
		hover=anchor(hover)
		if tiles.has(hover):
			var o=tiles[hover]
			hint.text=o.get("name",NAMES[o.id][o.level])+("   •   Repair required" if o.broken else "   •   R to rotate")
		elif hint.text.ends_with("rotate") or hint.text.ends_with("required"): select(-1)

func simulate(dt):
	elapsed+=dt
	for i in sites.size():
		if i!=site and int(elapsed/5)!=int((elapsed-dt)/5):
			for item in sites[i].values():
				if item.id<2 and not item.broken:
					funds+=2+item.level+i
	arrival-=dt
	var choices=[]
	for t in tiles:
		if tiles[t].id<2 and not tiles[t].broken: choices.append(t)
	if arrival<=0 and choices.size()>0:
		arrival=maxf(1.5,5-tiles.size()*0.25)
		var party=[1,1,1,2,3,4].pick_random()
		guests.append({"dest":choices.pick_random(),"age":0.0,"party":party})
		visits+=party
		funds+=(2+site)*party
		for item in tiles.values():
			if item.id==4: funds+=party*[1,3,6][item.level]
	for g in guests.duplicate():
		var old=g.age
		g.age+=dt
		if old<3 and g.age>=3 and tiles.has(g.dest):
			var obj=tiles[g.dest]
			if obj.id<2 and not obj.broken:
				funds+=obj.id+1+obj.level*2
				obj.uses+=1
				obj.broken=obj.uses>=8+obj.level*4
		if g.age>=8: guests.erase(g)

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel"):
		popup.hide()
		select(-1)
	if popup.visible: return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_HOME:
			room.focus=Vector3.ZERO
			room.angle=.57
			room.camera.size=14.6
		if event.keycode==KEY_R:
			if moving!=null or tool in [0,1,2,3,7]:
				turn=(turn+1)%4
				hint.text="Facing %d°   •   Click to place   •   R rotate   •   Esc cancel"%(turn*90)
			elif tiles.has(hover): rotate_tile(hover)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT:
			act(room.pick(event.position,tool in [-1,4,5,6] and moving==null))
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			room.camera.size=clampf(room.camera.size+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),5,20)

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

func fits(t,o,angle,ignore=null):
	for cell in footprint(t,o,angle):
		if cell==DOOR or not Rect2i(0,0,12,7).has_point(cell): return false
		var owner=anchor(cell)
		if tiles.has(owner) and owner!=ignore: return false
	return true

func rotate_tile(t):
	var next=(tiles[t].get("turn",0)+1)%4
	if fits(t,tiles[t],next,t): tiles[t].turn=next
	else: hint.text="Rotation blocked • Move the table to a clear pair of tiles"

func migrate(floor_tiles):
	# Keep every original anchor reserved when expanding single-tile tables.
	var used=floor_tiles.duplicate()
	var refund=0
	for t in floor_tiles.keys():
		var o=floor_tiles[t]
		if o.get("kind")!="Pinball": continue
		var placed=false
		var candidates=[t]
		for x in 12:
			for y in 7:
				var alt=Vector2i(x,y)
				if alt!=DOOR and not used.has(alt): candidates.append(alt)
		for origin in candidates:
			for step in 4:
				var angle=(o.get("turn",0)+step)%4
				var second=footprint(origin,o,angle)[1]
				if used.has(second) or second==DOOR or not Rect2i(0,0,12,7).has_point(second): continue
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
			refund+=price_for(o.id,o.level)
	return refund

func act(t):
	if not Rect2i(0,0,12,7).has_point(t) or t==DOOR: return
	if moving!=null:
		if not fits(t,tiles[moving],turn,moving):
			hint.text="Blocked • Choose clear floor space or press R"
			return
		var moved=tiles[moving]
		tiles.erase(moving)
		moved.turn=turn
		tiles[t]=moved
		select(-1)
		return
	if tool in [0,1,2,3,7]:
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
		elif tool==4:
			moving=t
			turn=o.get("turn",0)
			hint.text="Choose a vacant tile"
			return
		elif tool==-1 and (o.id<2 or o.id==4):
			if o.broken: repair(o,0)
			else: inspect_item(o)
		else: return
	elif tool in [0,1,2,3,7]:
		var id=4 if tool==7 else tool
		if funds<price_for(id,tier):
			hint.text="Insufficient funds"
			return
		funds-=price_for(id,tier)
		tiles[t]={"id":id,"level":tier,"uses":0,"broken":false,"turn":turn}
		tiles[t].merge(chosen)
	select(-1)

func show_menu(title):
	challenge=""
	for child in menu.get_children():
		menu.remove_child(child)
		child.queue_free()
	var label=Label.new()
	label.text=title
	label.modulate=Color("ffcf80")
	label.add_theme_font_size_override("font_size",19)
	menu.add_child(label)
	var close=button(menu,"Close   ×",popup.hide)
	close.size_flags_horizontal=Control.SIZE_SHRINK_END
	menu.add_theme_constant_override("separation",8)
	popup.position=Vector2(440,96)
	popup.custom_minimum_size.x=426
	popup.show()
	popup.reset_size()

func save_game():
	var file=FileAccess.open(SAVE,FileAccess.WRITE)
	if not file:
		hint.text="Could not save"
		return
	file.store_var([funds,sites,visits,elapsed,lesson,site])
	hint.text="Museum saved locally"

func confirm_load():
	if not FileAccess.file_exists(SAVE):
		hint.text="No local save yet"
		return
	show_menu("Replace current museum with saved game?")
	button(menu,"Load museum",func():
		var data=FileAccess.open(SAVE,FileAccess.READ).get_var()
		funds=data[0]
		sites=data[1]
		var refund=0
		for floor_tiles in sites: refund+=migrate(floor_tiles)
		funds+=refund
		site=data[5]
		tiles=sites[site]
		visits=data[2]
		elapsed=data[3]
		lesson=data[4]
		guests.clear()
		select(-1)
		if refund: hint.text="No space for some old pinball tables • £%d refunded"%refund
		popup.hide())

func inspect_item(o):
	show_menu(o.get("name",NAMES[o.id][o.level])+"   /   Level "+str(o.level+1))
	var card=Label.new()
	card.text=COFFEE if o.id==4 else o.get("fact",HISTORY[o.id][o.level])
	if o.get("kind","Computers" if o.id==0 else "")=="Computers": card.text+="\n\nBASIC was developed at Dartmouth College in 1964\nby John Kemeny and Thomas Kurtz."
	menu.add_child(card)
	if o.get("kind","Computers" if o.id==0 else "")=="Computers": button(menu,"Museum lesson   /   Learn BASIC",basic)
	if o.id==1 and o.get("kind","Arcade") in ["Arcade","Consoles","Pinball"]: button(menu,"Museum mini-game   /   Star Tap",arcade)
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
			inspect_item(o))
		upgrade.disabled=funds<price

func premises():
	show_menu("Property office   /   £%d"%funds)
	var info=Label.new()
	info.text="Each property adds a separate exhibition floor.\nOther sites earn £2–£6 per working machine every 5s."
	menu.add_child(info)
	for i in SITES.size():
		var price=0 if i<sites.size() else PRICES[i]
		var title=SITES[i]+"   •   £%d admission   "%(2+i)
		title+=("Buy £"+str(price)) if price else ("Current" if i==site else "Visit")
		var option=button(menu,title,func():
			if price:
				funds-=price
				sites.append({})
			site=i
			tiles=sites[i]
			guests.clear()
			select(-1)
			popup.hide())
		option.disabled=i==site or i>sites.size() or funds<price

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
			tab.add_theme_color_override("font_color",Color("7bffda"))
			tab.text="▸  "+groups[i]
	var list=DATA.get(kind,["Plant|15|Decor","Bench|25|Seating","Coffee & snacks|110|Upgrade to a café"])
	var grid=GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	body.add_child(grid)
	var fact=Label.new()
	fact.text="Hover for history   •   Prices are in-game values"
	fact.modulate=Color("84dbce")
	menu.add_child(fact)
	for i in range(page*10,min(list.size(),page*10+10)):
		var parts=list[i].split("|")
		var id=([2,3,4][i] if category==8 else (0 if category==0 else 1))
		var level=0 if category==8 else i%3
		var data={} if category==8 else {"kind":kind,"name":parts[0],"fact":parts[1]+"   /   "+kind+"\n"+parts[2]}
		var cost=price_for(id,level)
		var title=parts[0]+"     £"+str(cost)+"\n"+(parts[2] if category==8 else parts[1]+"   •   Display "+str(level+1))
		var item=button(grid,title,choose.bind(id,level,data))
		item.custom_minimum_size=Vector2(414,78)
		item.alignment=HORIZONTAL_ALIGNMENT_LEFT
		item.add_theme_font_size_override("font_size",15)
		if kind=="Pinball": item.text+="   •   1 × 2 tiles"
		item.mouse_entered.connect(func(): fact.text=parts[2])
		item.disabled=cost>funds or (id==4 and tiles.values().any(func(o): return o.id==4))
	var nav=HBoxContainer.new()
	menu.add_child(nav)
	button(nav,"Previous",catalogue.bind(category,page-1)).disabled=page==0
	button(nav,"Next",catalogue.bind(category,page+1)).disabled=(page+1)*10>=list.size()
	var label=Label.new()
	label.text="   Page %d / %d     •     %d items     •     UK availability may vary."%[page+1,ceili(list.size()/10.0),list.size()]
	nav.add_child(label)

func choose(id,level,data):
	select(-1)
	tool=7 if id==4 else id
	chosen=data
	tier=level
	hint.text="Place "+data.get("name",NAMES[id][level])+"   •   R rotate   •   Esc cancel"
	popup.hide()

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
		tick_game(0)
		return
	shots+=1
	if shots==(6 if beginner else 12):
		funds+=25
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
			input.select_all()
			tick_game(0)
			return
		round_index+=1
		input.clear()
		if round_index==(3 if beginner else 4):
			lesson+=1
			funds+=30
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
				remaining-=4
				tick_game(0)
				return
			round_index+=1
			if round_index==(3 if beginner else 5):
				o.broken=false
				o.uses=0
				show_menu("Diagnostics passed   /   Machine restored")
			else: fault_prompt())
	fault_prompt()

func fault_prompt():
	menu.get_child(0).text="Repair   /   %d of %d    •    Wrong choice costs 4s\n%s"%[round_index+1,3 if beginner else 5,sequence[round_index][0]]
