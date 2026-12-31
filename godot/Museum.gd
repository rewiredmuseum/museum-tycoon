extends Node2D

const ITEMS = ["Computer", "Arcade", "Plant", "Bench"]
const COST = [90,150,15,25]
const DOOR = Vector2i(6,6)
const SAVE = "user://estate.save"
var art = []
var frames = []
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
		style.bg_color = Color("294455") if state=="normal" else Color("a05032")
		style.set_corner_radius_all(7)
		style.content_margin_left = 13
		style.content_margin_right = 13
		b.add_theme_stylebox_override(state,style)
	parent.add_child(b)
	return b

func _ready():
	for skin in 5:
		for frame in 2:
			frames.append(load("res://art/guest%d%d.png"%[skin,frame]))
	popup.visibility_changed.connect(func(): challenge="")
	tiles[Vector2i(2,2)]={"id":4,"level":0,"uses":0,"broken":false}
	sites.append(tiles)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for id in ["homecomp","arcade","plant","bench"]:
		art.append(load("res://art/"+id+".png"))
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
	dock.position = Vector2(52,699)
	dock.add_theme_constant_override("separation",9)
	button(dock,"＋ Build catalogue",func(): catalogue(0))
	button(dock,"Computers",func(): catalogue(0))
	button(dock,"Arcade",func(): catalogue(1))
	button(dock,"Furnishings",func(): catalogue(2))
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
	add_child(popup)
	var panel = StyleBoxFlat.new()
	panel.bg_color = Color("142735")
	panel.set_corner_radius_all(14)
	panel.set_content_margin_all(24)
	popup.add_theme_stylebox_override("panel",panel)
	popup.add_child(menu)
	popup.hide()

func select(n):
	tier=0
	tool=n
	moving=null
	hint.text=["Place computer","Place arcade","Place plant","Place bench","Pick an item to move","Sell for half price","Open the build catalogue or click a machine to play"][n]
	if n>=0: hint.text+="    •    Esc to cancel"

func pos(t):
	return Vector2(567+(t.x-t.y)*46.416,211.875+(t.x+t.y+1)*23.208)

func _process(dt):
	if challenge!="": tick_game(dt)
	var m=get_local_mouse_position()-Vector2(567,211.875)
	hover=Vector2i(Vector2(m.x/92.832+m.y/46.416,m.y/46.416-m.x/92.832).floor())
	if not popup.visible and speed>0:
		simulate(dt*speed)
	status.text="RE:WIRED   /   %s    £%d       •       DAY %d       •       %d VISITS       •       %s"%[SITES[site],funds,1+int(elapsed/60),visits,"PAUSED" if speed==0 else str(speed)+"×"]
	queue_redraw()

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
		guests.append({"dest":choices.pick_random(),"age":0.0,"skin":visits%5})
		visits+=1
		funds+=2+site
		for item in tiles.values():
			if item.id==4: funds+=[1,3,6][item.level]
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

func _draw():
	draw_texture(preload("res://art/room.png"),Vector2.ZERO)
	if Rect2i(0,0,12,7).has_point(hover):
		var p=pos(hover)
		var valid=hover!=DOOR and not tiles.has(hover)
		if tool>=0 and tool<4 or moving!=null:
			draw_colored_polygon([p+Vector2(-46,0),p+Vector2(0,-23),p+Vector2(46,0),p+Vector2(0,23)],Color("66ffda88") if valid else Color("fa555599"))
			if valid:
				var id=tool if moving==null else tiles[moving].id
				if id<4: draw_texture(art[id],p-Vector2(72,140),Color(1,1,1,0.6))
	var order=tiles.keys()
	order.sort_custom(func(a,b): return pos(a).y<pos(b).y)
	for t in order:
		var item=tiles[t]
		var at=pos(t)
		if item.id==4:
			draw_cafe(at,item.level)
		else:
			var tint=[Color.WHITE,Color("91ffed"),Color("ffca83")][item.level]
			draw_texture(art[item.id],at-Vector2(72,140),tint)
		if hover==t or item.broken:
			var caption=NAMES[item.id][item.level]
			if item.broken: caption="⚠ Repair  •  "+caption
			draw_rect(Rect2(at-Vector2(106,118),Vector2(212,28)),Color("102538"))
			draw_string(ThemeDB.fallback_font,at-Vector2(106,99),caption,HORIZONTAL_ALIGNMENT_CENTER,212,14,Color.WHITE)
	for g in guests:
		var at=pos(DOOR).lerp(pos(g.dest)+Vector2(-32,17),clampf(min(g.age,8-g.age)/3,0,1))
		var sprite=frames[g.skin*2+int(g.age*6)%2]
		draw_texture_rect(sprite,Rect2(at-Vector2(14,40),Vector2(28,42)),false)

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel"):
		popup.hide()
		select(-1)
	if popup.visible: return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var target = hover
		if tool == -1 or tool == 5 or (tool == 4 and moving == null):
			var depth = -1
			for t in tiles:
				var local = get_local_mouse_position()-pos(t)
				if abs(local.x)<29 and local.y<=8 and local.y>=-74 and pos(t).y>depth:
					target=t
					depth=pos(t).y
		act(target)

func act(t):
	if not Rect2i(0,0,12,7).has_point(t) or t==DOOR: return
	if tiles.has(t):
		var o=tiles[t]
		if o.id==4 and tool==5:
			hint.text="The catering station can be moved or upgraded"
			return
		if tool==5:
			funds+=int(price_for(o.id,o.level)/2)
			tiles.erase(t)
		elif tool==4:
			moving=t
			hint.text="Choose a vacant tile"
			return
		elif tool==-1 and (o.id<2 or o.id==4):
			if o.broken: repair(o,0)
			else: inspect_item(o)
		else: return
	elif moving!=null:
		tiles[t]=tiles[moving]
		tiles.erase(moving)
	elif tool>=0 and tool<4:
		if funds<price_for(tool,tier):
			hint.text="Insufficient funds"
			return
		funds-=price_for(tool,tier)
		tiles[t]={"id":tool,"level":tier,"uses":0,"broken":false}
	select(-1)

func show_menu(title):
	challenge=""
	for child in menu.get_children():
		menu.remove_child(child)
		child.queue_free()
	var label=Label.new()
	label.text=title
	label.modulate=Color("ffcf80")
	menu.add_child(label)
	button(menu,"Close",popup.hide)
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
		site=data[5]
		tiles=sites[site]
		visits=data[2]
		elapsed=data[3]
		lesson=data[4]
		guests.clear()
		select(-1)
		popup.hide())

func inspect_item(o):
	show_menu(NAMES[o.id][o.level]+"   /   Level "+str(o.level+1))
	var card=Label.new()
	card.text=COFFEE if o.id==4 else HISTORY[o.id][o.level]
	if o.id==0: card.text+="\n\nBASIC was developed at Dartmouth College in 1964\nby John Kemeny and Thomas Kurtz."
	menu.add_child(card)
	if o.id==0: button(menu,"Museum lesson   /   Learn BASIC",basic)
	if o.id==1: button(menu,"Museum mini-game   /   Star Tap",arcade)
	if o.id==4:
		var rate=Label.new()
		rate.text="Catering income   £%d per visitor"%[1,3,6][o.level]
		menu.add_child(rate)
	if o.level<2:
		var price=[180,420][o.level]
		var detail="   +£2 per play" if o.id!=4 else "   £%d per guest"%[3,6][o.level]
		var upgrade=button(menu,NAMES[o.id][o.level+1]+"   £"+str(price)+detail,func():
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
				sites.append({Vector2i(2,2):{"id":4,"level":0,"uses":0,"broken":false}})
			site=i
			tiles=sites[i]
			guests.clear()
			select(-1)
			popup.hide())
		option.disabled=i==site or i>sites.size() or funds<price

func draw_cafe(at,level):
	var width=48+level*14
	var corner=at-Vector2(width/2,34)
	draw_rect(Rect2(corner,Vector2(width,38)),Color("763f35"))
	draw_rect(Rect2(corner+Vector2(3,4),Vector2(width-6,29)),Color("219184"))
	draw_rect(Rect2(corner-Vector2(2,3),Vector2(width+4,7)),Color("ffdb90"))
	draw_rect(Rect2(corner+Vector2(4,-28),Vector2(22,26)),Color("253143"))
	draw_rect(Rect2(corner+Vector2(7,-25),Vector2(16,6)),Color("78efcb"))
	draw_rect(Rect2(corner+Vector2(11,-13),Vector2(9,9)),Color.WHITE)
	for i in 3:
		draw_rect(Rect2(corner+Vector2(30+i*4,-10-i*2),Vector2(4,7+i*2)),Color("fa9246"))
	if level>0:
		for i in 8:
			draw_rect(Rect2(corner+Vector2(i*width/8,-46),Vector2(width/8+1,14)),Color("ff735c") if i%2 else Color("fff2c7"))
	if level==2:
		draw_circle(at+Vector2(34,5),13,Color("ffe6aa"))
		draw_circle(at+Vector2(34,4),5,Color("88442c"))
	draw_string(ThemeDB.fallback_font,corner+Vector2(0,23),"CAFÉ" if level==2 else "☕",HORIZONTAL_ALIGNMENT_CENTER,width,13)

func price_for(id,level):
	return COST[id]+[0,180,600][level]

func catalogue(category):
	select(-1)
	show_menu("BUILD   /   Choose an item      •      £%d"%funds)
	var tabs=HBoxContainer.new()
	menu.add_child(tabs)
	for i in 3:
		var tab=button(tabs,["Computers","Arcade","Furnishings"][i],func(): catalogue(i))
		tab.disabled=i==category
	for i in (2 if category==2 else 3):
		var id=category+i if category==2 else category
		var level=0 if category==2 else i
		var cost=price_for(id,level)
		var row=HBoxContainer.new()
		menu.add_child(row)
		var icon=TextureRect.new()
		icon.texture=art[id]
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size=Vector2(72,90)
		row.add_child(icon)
		var info="Decor" if category==2 else "£%d per play   •   %d uses"%( [id+1+level*2,8+level*4] )
		var pick=button(row,"%s     £%d\n%s"%[NAMES[id][level],cost,info],func():
			select(id)
			tier=level
			hint.text="Place %s   •   £%d   •   Esc to cancel"%[NAMES[id][level],cost]
			popup.hide())
		pick.custom_minimum_size.x=330
		pick.disabled=cost>funds

func start_challenge(kind,seconds):
	show_menu(kind)
	challenge=kind
	remaining=seconds
	misses=0
	round_index=0
	clock=Label.new()
	menu.add_child(clock)

func tick_game(dt):
	remaining-=dt
	if remaining<=0 or misses>=3:
		show_menu("Challenge failed   /   "+("Time expired" if remaining<=0 else "Three errors"))
		return
	clock.text="%.1fs left     •     %d lives"%[remaining,3-misses]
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
	beat=1.65-shots*0.075
	menu.get_child(0).text="Star Tap   /   %d of 12   •   Hit ★ before it moves"%shots
	for i in 16:
		board.get_child(i).text="★" if i==rng_target else ["✧","✦","·"].pick_random()

func hit(i):
	if challenge!="Star Tap": return
	if i!=rng_target:
		misses+=1
		tick_game(0)
		return
	shots+=1
	if shots==12:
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
		if round_index==4:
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
	menu.get_child(0).text="BASIC   /   %d of 4\n%s"%[round_index+1,questions[round_index][0]]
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
			if round_index==5:
				o.broken=false
				o.uses=0
				show_menu("Diagnostics passed   /   Machine restored")
			else: fault_prompt())
	fault_prompt()

func fault_prompt():
	menu.get_child(0).text="Repair   /   %d of 5    •    Wrong choice costs 4s\n%s"%[round_index+1,sequence[round_index][0]]
