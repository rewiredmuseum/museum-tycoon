extends RefCounted
# Building works: plan changes to the floor and walls, see the price, then build.
# Inside work is done at once. Outside walls close the museum for some days.
const Plan=preload("res://Plan.gd")
const Style=preload("res://Style.gd")
const DAY=60.0
const TOOLS=[
	["room","Add a room","Drag a rectangle. It gets walls and a doorway, and any missing floor is built."],
	["extend","Extend the floor","Drag over the land behind or beside the building."],
	["remove","Remove floor","Drag over floor to take it away. Exhibits there go into storage."],
	["wall","Inside wall","Drag along the floor lines to put up a partition."],
	["doorway","Doorway","Click a wall to open a doorway in it, or a floor line to add one."],
	["clear","Take down wall","Drag along inside walls, or click one."],
	["floor","Change flooring","Click a room to try the next finish."]]
var game
var active=false
var tool="room"
var draft
var history=[]
var job={}           # {plan, left, total, cost} while the museum is closed.
var from=null        # Where the current drag began, in tiles.
var panel=PanelContainer.new()
var notes: Label
var totals: Label
var start: Button
var undo: Button
var keys={}

func _init(museum): game=museum

func build_panel():
	panel.add_theme_stylebox_override("panel",Style.panel(18))
	panel.position=Vector2(1004,78)
	game.add_child(panel)
	var column=VBoxContainer.new()
	column.add_theme_constant_override("separation",7)
	panel.add_child(column)
	var title=Label.new()
	title.text="Building works"
	Style.title(title,22)
	column.add_child(title)
	var grid=GridContainer.new()
	grid.columns=2
	column.add_child(grid)
	for row in TOOLS:
		keys[row[0]]=game.button(grid,row[1],choose.bind(row[0]))
		keys[row[0]].custom_minimum_size=Vector2(152,36)
		keys[row[0]].add_theme_font_size_override("font_size",15)
	notes=line(column,14,Style.SOFT)
	notes.custom_minimum_size=Vector2(308,44)
	totals=line(column,14,Style.TEXT)
	totals.custom_minimum_size=Vector2(308,110)
	start=game.button(column,"Start work",commit)
	Style.button(start,true)
	var row=HBoxContainer.new()
	column.add_child(row)
	undo=game.button(row,"Undo",step_back)
	var leave=game.button(row,"Leave",close)
	for b in [undo,leave]: b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.hide()

func line(parent,points,color):
	var label=Label.new()
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",color)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func open():
	game.popup.hide()
	game.select(-1)
	if not job.is_empty():
		game.hint.text="The builders are already at work   •   "+status()
		return
	active=true
	draft=game.plan.copy()
	history.clear()
	from=null
	panel.show()
	game.dock.hide()
	game.hint.text="Q/E orbit   •   WASD pan   •   Wheel zoom   •   Esc to leave"
	choose("room")

func close():
	active=false
	from=null
	panel.hide()
	game.dock.show()
	game.room.mark_out([])
	if draft and not draft.save()==game.plan.save(): game.room.lay_out(game.plan,game.site)
	draft=null
	game.select(-1)

func choose(id):
	tool=id
	from=null
	for key in keys: Style.button(keys[key],key==id)
	refresh()

func remember():
	history.append(draft)
	draft=draft.copy()

func step_back():
	if history.is_empty(): return
	draft=history.pop_back()
	game.room.lay_out(draft,game.site)
	refresh()

func input(event):
	if event is InputEventMouseMotion:
		outline(game.room.spot(event.position))
		return
	if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT: return
	var at=game.room.spot(event.position)
	if event.pressed: from=at
	elif from!=null:
		var began=from
		from=null
		apply(began,at)

static func area_of(a,b):
	var one=Vector2i(a.floor())
	var two=Vector2i(b.floor())
	return Rect2i(Vector2i(mini(one.x,two.x),mini(one.y,two.y)),(one-two).abs()+Vector2i.ONE)

static func edges_of(a,b):
	# A short drag means the nearest floor line, a long one a straight run.
	if a.distance_to(b)<.5:
		var cell=Vector2i(a.floor())
		var part=a-Vector2(cell)
		var gaps=[part.y,part.x,1-part.y,1-part.x]
		return [Plan.edge(cell,cell+Plan.SIDES[gaps.find(gaps.min())])]
	var one=Vector2i(a.round())
	var two=Vector2i(b.round())
	var result=[]
	if absf(a.x-b.x)>=absf(a.y-b.y):
		for x in range(mini(one.x,two.x),maxi(one.x,two.x)): result.append(Vector3i(x,one.y-1,1))
	else:
		for y in range(mini(one.y,two.y),maxi(one.y,two.y)): result.append(Vector3i(one.x-1,y,0))
	return result

func outline(at):
	var a=from if from!=null else at
	var shapes=[]
	var land=draft.land()
	shapes.append([Rect2(land),"ffffff12",-.2])
	if tool in ["room","extend","remove","floor"]:
		var rect=area_of(a,at).intersection(land)
		if rect.has_area(): shapes.append([Rect2(rect),{"remove":"e2573f88","floor":"c9a86a55"}.get(tool,"56e9da66"),.05])
	else:
		for e in edges_of(a,at):
			if not Plan.sides_of(e).all(draft.has): continue
			shapes.append([Rect2(e.x+1,e.y,0,1) if e.z==0 else Rect2(e.x,e.y+1,1,0),"e2573fcc" if tool=="clear" else "56e9dacc",.1])
	game.room.mark_out(shapes)

func apply(a,b):
	remember()
	var rect=area_of(a,b)
	var finish=draft.cells[draft.doors[0]]
	match tool:
		"room":
			if rect.size.x<2 or rect.size.y<2:
				history.pop_back()
				refresh("Rooms are at least 2 × 2 tiles. Drag from corner to corner.")
				return
			var busy={}
			for t in game.tiles:
				for cell in game.footprint(t,game.tiles[t],game.tiles[t].get("turn",0)): busy[cell]=true
			draft.partition(rect,finish,busy)
		"extend": draft.fill(rect,finish)
		"remove": draft.erase(rect)
		"floor":
			var cell=Vector2i(a.floor())
			if draft.has(cell):
				var next=(draft.cells[cell]+1)%Plan.FINISHES.size()
				for tile in draft.reach(cell,false): draft.cells[tile]=next
		_:
			for e in edges_of(a,b):
				if not Plan.sides_of(e).all(draft.has): continue
				if tool=="wall": draft.inner[e]=Plan.WALL
				elif tool=="doorway": draft.inner[e]=Plan.DOORWAY
				else: draft.inner.erase(e)
	if draft.save()==history.back().save():
		draft=history.pop_back()
		refresh("Nothing to change there.")
		return
	game.room.lay_out(draft,game.site)
	refresh()

func stranded():
	# Exhibits that would lose their floor or their last way in.
	var now=game.plan
	var before=game.cheats.cut_off()
	game.plan=draft
	var moved=game.tiles.keys().filter(func(t): return not game.stands(t,game.tiles[t]))
	var shut=game.cheats.cut_off().filter(func(t): return t not in before and t not in moved)
	game.plan=now
	return [moved,shut]

func problem(c):
	if not draft.sound(): return "Part of the building has no way in. Add a doorway."
	if c.cost==0: return "Nothing planned yet."
	if game.funds<c.cost: return "You need £%d more."%(c.cost-game.funds)
	return ""

func refresh(message=""):
	var c=draft.changes(game.plan)
	var about=TOOLS.filter(func(row): return row[0]==tool)[0][2]
	notes.text=message if message!="" else about
	var rows=[]
	for part in [["added","floor built"],["removed","floor removed"],["walls","wall"],["doorways","doorway"],["cleared","wall taken down"],["floors","new flooring"]]:
		if c[part[0]]: rows.append("%d × %s   £%d"%[c[part[0]],part[1],c[part[0]]*Plan.RATES[part[0]]])
	if c.cost:
		rows.append("Museum closed for %d day%s"%[c.days,"s" if c.days>1 else ""] if c.days else "The museum stays open")
		if c.days: rows.append("Bills still to pay   about £%d"%(c.days*daily()))
		if c.days and not game.events.booking.is_empty(): rows.append("Cancels your booking. Rating −0.2")
		var lost=stranded()
		if lost[0].size(): rows.append("%d item%s to storage"%[lost[0].size(),"" if lost[0].size()==1 else "s"])
		if lost[1].size(): rows.append("⚠ %d exhibit%s out of reach"%[lost[1].size(),"" if lost[1].size()==1 else "s"])
	var trouble=problem(c)
	if trouble!="": rows.append(trouble)
	totals.text="\n".join(rows)
	start.text="Start work   •   £%d"%c.cost if c.cost else "Start work"
	start.disabled=trouble!=""
	undo.disabled=history.is_empty()
	panel.reset_size()

func daily():
	var costs=game.bills()
	return costs[0]+costs[1]+(10 if game.staff[0] else 0)+(18 if game.staff[1] else 0)

func commit():
	var c=draft.changes(game.plan)
	if problem(c)!="": return
	game.funds-=c.cost
	var next=draft
	draft=null
	active=false
	panel.hide()
	game.dock.show()
	game.room.mark_out([])
	game.select(-1)
	if c.days==0:
		finish(next)
		game.hint.text="Work finished   •   £%d   •   The museum stayed open"%c.cost
		return
	job={"plan":next,"left":c.days*DAY,"total":c.days*DAY,"cost":c.cost}
	game.guests.clear()
	game.events.offer=""
	if not game.events.booking.is_empty():
		game.events.booking={}
		game.ratings.shift(-.2)
	game.room.lay_out(game.plan,game.site)
	show_site()
	game.sound.cue("fixed")
	game.hint.text="Closed for building works   •   "+status()

func show_site():
	var cells={}
	if not job.is_empty():
		for cell in job.plan.cells:
			if not game.plan.has(cell): cells[cell]=true
		for cell in game.plan.cells:
			if not job.plan.has(cell): cells[cell]=true
	game.room.scaffold(cells)

func finish(next):
	job={}
	game.plans[game.site]=next
	game.plan=next
	game.room.lay_out(next,game.site)
	show_site()
	game.store_misfits()
	game.sound.cue("win")

func tick(dt):
	if job.is_empty(): return
	job.left-=dt
	if job.left>0: return
	finish(job.plan)
	game.hint.text="Building works finished   •   The museum is open again"

func status():
	if job.is_empty(): return ""
	var days=job.left/DAY
	return "opens in less than a day" if days<1 else "opens in %.1f days"%days

func save(): return {} if job.is_empty() else {"plan":job.plan.save(),"left":job.left,"total":job.total,"cost":job.cost}

func restore(data):
	job=data.duplicate()
	if job.size(): job.plan=Plan.restore(job.plan)
	show_site()
