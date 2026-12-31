extends RefCounted
# Testing tools. Open with the ` key or F1, then type a quote or press a button.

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

func _init(museum): game=museum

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
	game.show_menu("Testing tools   /   Type a film quote or press a button")
	var input=LineEdit.new()
	input.placeholder_text="Quote, then Enter"
	game.menu.add_child(input)
	input.text_submitted.connect(func(text):
		if not enter(text):
			input.clear()
			input.placeholder_text="Nothing happened. Hover a button for its quote."
			game.sound.cue("miss"))
	var grid=GridContainer.new()
	grid.columns=2
	game.menu.add_child(grid)
	for row in LIST:
		var b=game.button(grid,row[2],run.bind(row[3],row[0]))
		b.tooltip_text="“%s”   %s"%[row[0],row[1]]
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for id in ["school","retro","press"]:
		var b=game.button(grid,game.events.KINDS[id].title+" now",run.bind(id))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	input.grab_focus()

func cash():
	game.funds+=10000
	return "+£10,000"

func joshua():
	game.funds+=1000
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
		var t=Vector2i(randi_range(0,11),randi_range(0,6))
		if t!=game.DOOR and not taken.has(t) and game.litter[game.site].size()<12: game.litter[game.site][t]=true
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
	# Rows against both long walls and one island, with two-tile aisles.
	# Occupied tiles are left alone, so an existing layout is kept. Anything that
	# would cut an exhibit off from visitors is skipped.
	game.guests.clear()
	var added=0
	var amenities=[[3,Vector2i(0,0),0],[5,Vector2i(6,0),0],[2,Vector2i(11,0),0],[4,Vector2i(11,6),2],[2,Vector2i(0,6),2],[3,Vector2i(8,6),2]]
	for entry in amenities:
		if (entry[0]==4 and game.has_cafe()) or (entry[0]==5 and game.has_speaker()): continue
		added+=int(put(entry[1],entry[0],0,{},entry[2]))
	var queues={}
	for kind in DATA:
		queues[kind]=Array(DATA[kind]).filter(func(row): return game.displayed(row.split("|")[0])==0)
	for x in [1,9]: added+=int(next_exhibit(Vector2i(x,3),"Pinball",queues,1))
	var kinds=DATA.keys().filter(func(kind): return kind!="Pinball")
	var spots=[]
	for x in 12:
		spots.append([Vector2i(x,0),0])
		if x in [0,3,4,7,8,11]: spots.append([Vector2i(x,3),0 if x%2 else 2])
		if x<5 or x>7: spots.append([Vector2i(x,6),2])
	var i=0
	for spot in spots:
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
	# Exhibits that visitors cannot walk to.
	var taken=game.blocked()
	return game.tiles.keys().filter(func(t):
		return game.tiles[t].id<2 and game.route(game.DOOR,game.stops(t),taken).is_empty())
