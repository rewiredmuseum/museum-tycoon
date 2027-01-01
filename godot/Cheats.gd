extends RefCounted
# Ctrl+Shift+C opens the cheat bar, as in The Sims. F1 opens the same cheats as buttons.

const DATA=preload("res://Collection.gd").DATA
const LIST=[
	["Shall we play a game?","WarGames","Full museum","fill"],
	["Hack the planet","Hackers","+ £10,000","cash"],
	["It's a UNIX system! I know this!","Jurassic Park","Repair and clean everything","fix"],
	["There is no spoon","The Matrix","Upgrade every display","upgrade"],
	["Greetings, programs!","Tron","Coach party now","coach"],
	["Great Scott!","Back to the Future","Skip to closing time","close"],
	["I'm gonna wreck it!","Wreck-It Ralph","Break machines, drop litter","wreck"],
	["Joshua","WarGames","+ £1,000","joshua"]]
var game
var bar=PanelContainer.new()
var entry=LineEdit.new()
var reply=Label.new()
var recent=""

func _init(museum): game=museum

func build_bar():
	var style=StyleBoxFlat.new()
	style.bg_color=Color("07131c")
	style.set_content_margin_all(12)
	bar.add_theme_stylebox_override("panel",style)
	bar.size=Vector2(1366,70)
	bar.z_index=5
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",14)
	bar.add_child(row)
	entry.custom_minimum_size.x=560
	entry.placeholder_text="Type a cheat, then Enter"
	entry.keep_editing_on_text_submit=true
	entry.add_theme_font_size_override("font_size",20)
	row.add_child(entry)
	row.add_child(reply)
	reply.modulate=Color("ffcf80")
	game.add_child(bar)
	bar.hide()
	entry.text_submitted.connect(submit)
	entry.gui_input.connect(func(event):
		if event is InputEventKey and event.pressed and event.keycode==KEY_UP:
			entry.text=recent
			entry.caret_column=recent.length()
			entry.accept_event())

func typing(): return bar.visible

func toggle_bar():
	if bar.visible:
		close_bar()
		return
	entry.clear()
	reply.text="help   •   list cheats          Esc   •   close"
	bar.show()
	entry.grab_focus()

func close_bar():
	entry.release_focus()
	bar.hide()

func submit(text):
	recent=text
	if plain(text)=="":
		close_bar()
	elif plain(text)=="help":
		close_bar()
		menu()
	elif enter(text): close_bar()
	else:
		reply.text="No such cheat. Type help for the list."
		game.sound.cue("miss")
		entry.clear()

static func plain(text):
	var out=""
	for c in text.to_lower():
		if (c>="a" and c<="z") or (c>="0" and c<="9"): out+=c
	return out

func enter(text):
	for row in LIST:
		if plain(text)==plain(row[0]):
			run(row[3],row[0])
			return true
	return false

func run(action,quote=""):
	game.select(-1)
	game.popup.hide()
	game.sound.say(action)
	var result=call(action)
	if action=="close": return
	game.hint.text=("“%s”   •   "%quote if quote!="" else "")+result

func menu():
	game.show_menu("Cheats   /   Ctrl+Shift+C to type them")
	var grid=GridContainer.new()
	grid.columns=2
	game.menu.add_child(grid)
	for row in LIST:
		var b=game.button(grid,"%s\n“%s”"%[row[2],row[0]],run.bind(row[3],row[0]))
		b.tooltip_text=row[1]
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for id in ["school","retro","press"]:
		var b=game.button(grid,game.events.KINDS[id].title+" now",run.bind(id))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL

func cash():
	game.funds+=10000
	game.folder.opening+=10000
	return "+£10,000"

func joshua():
	game.funds+=1000
	game.folder.opening+=1000
	return "GREETINGS, PROFESSOR FALKEN.   +£1,000"

func fix():
	for o in game.tiles.values():
		o.broken=false
		if o.has("uses"): o.uses=0
	game.litter[game.site].clear()
	return "Everything repaired and swept"

func upgrade():
	for o in game.tiles.values():
		if o.id<2 or o.id==4: o.level=2
	return "Every display upgraded"

func wreck():
	var count=0
	for o in game.tiles.values():
		if o.id<2 and (count==0 or randf()<.5):
			o.broken=true
			count+=1
	var taken=game.blocked()
	for i in 40:
		var t=game.plan.cells.keys().pick_random()
		if t not in game.doors and not taken.has(t) and game.litter[game.site].size()<12: game.litter[game.site][t]=true
	return "%d machines broken"%count

func close():
	game.elapsed=game.day()*60-.01
	game.simulate(.02)

func event(id):
	if not game.events.booking.is_empty(): return "Another booking is already in the diary"
	game.events.offer=""
	game.events.book(id,game.day())
	return game.events.KINDS[id].title+" arriving"+("" if game.events.suitable(id) else "   •   Too few suitable exhibits")

func coach(): return event("coach")
func school(): return event("school")
func retro(): return event("retro")
func press(): return event("press")

func fill():
	# Rows against both long walls and islands between, with two-tile aisles.
	# Occupied tiles are left alone, so an existing layout is kept. Anything that
	# would cut an exhibit off from visitors is skipped.
	game.guests.clear()
	var added=0
	var wide=game.area.x
	var front=game.area.y-1
	var middle=wide/2
	var amenities=[[3,Vector2i(0,0),0],[5,Vector2i(middle,0),0],[2,Vector2i(wide-1,0),0],[4,Vector2i(wide-1,front),2],[2,Vector2i(0,front),2],[3,Vector2i(middle+2,front),2]]
	for entry in amenities:
		if (entry[0]==4 and game.has_cafe()) or (entry[0]==5 and game.has_speaker()): continue
		added+=int(put(entry[1],entry[0],0,{},entry[2]))
	var queues={}
	for kind in DATA:
		queues[kind]=Array(DATA[kind]).filter(func(row): return game.displayed(row.split("|")[0])==0)
	var spots=[]
	for x in wide: spots.append([Vector2i(x,0),0])
	for y in range(3,front-2,3):
		for x in [1,wide-3]: added+=int(next_exhibit(Vector2i(x,y),"Pinball",queues,1))
		for x in wide:
			if x not in [middle-1,middle]: spots.append([Vector2i(x,y),0 if x%2 else 2])
	for x in wide:
		if absi(x-middle)>1: spots.append([Vector2i(x,front),2])
	# Parts of the building beyond the original rectangle.
	for cell in game.plan.cells:
		if not Rect2i(Vector2i.ZERO,game.area).has_point(cell) and posmod(cell.x+cell.y,2)==0: spots.append([cell,0])
	var kinds=DATA.keys().filter(func(kind): return kind!="Pinball")
	var i=0
	for spot in spots:
		for skip in kinds.size():
			if queues[kinds[i%kinds.size()]].size(): break
			i+=1
		if next_exhibit(spot[0],kinds[i%kinds.size()],queues,spot[1]):
			added+=1
			i+=1
	game.staff=[true,true]
	game.licence_until=maxi(game.licence_until,game.day()+29)
	return "%d items placed   •   Staff hired   •   Music licence paid"%added

func next_exhibit(t,kind,queues,angle):
	if queues[kind].is_empty(): return false
	var row=queues[kind][0].split("|")
	var data={"kind":kind,"name":row[0],"fact":row[1]+"   /   "+kind+"\n"+row[2]}
	if not put(t,0 if kind=="Computers" else 1,DATA[kind].find(queues[kind][0])%3,data,angle): return false
	queues[kind].pop_front()
	return true

func put(t,id,level,data,angle):
	var o={"id":id,"level":level,"uses":0,"broken":false,"turn":angle}
	o.merge(data)
	if not game.fits(t,o,angle): return false
	var before=cut_off()
	game.tiles[t]=o
	if cut_off().any(func(cell): return cell not in before):
		game.tiles.erase(t)
		return false
	game.litter[game.site].erase(t)
	return true

func cut_off():
	# Exhibits that visitors cannot walk to, from one search of the whole floor.
	var taken=game.blocked()
	var reached={game.DOOR:true}
	var queue=[game.DOOR]
	for cell in queue:
		for step in game.STEPS:
			var next=cell+step
			if reached.has(next) or taken.has(next) or not game.plan.passable(cell,next): continue
			reached[next]=true
			queue.append(next)
	return game.tiles.keys().filter(func(t):
		return game.tiles[t].id<2 and not game.stops(t).any(func(cell): return reached.has(cell)))
