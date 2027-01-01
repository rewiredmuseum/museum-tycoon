extends RefCounted
# The floor plan of one building: its tiles, their finish and the inner walls.
# Tiles may have negative coordinates, because a building can grow beyond the
# rectangle it started from.
const FINISHES=["Oak boards","Terrazzo","Carpet","Concrete"]
const SIDES=[Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]
const WALL=1
const DOORWAY=2
const SPARE=4        # Tiles of land behind and beside the building.
const RATES={"added":45,"removed":15,"walls":8,"doorways":20,"cleared":5,"floors":4}
var area=Vector2i(12,7)
var doors=[]         # Entrance tiles in the front wall. These never move.
var cells={}         # Tile to finish.
var inner={}         # Edge to WALL or DOORWAY, see edge().

static func make(dims,entrances,seed_=0,finish=0):
	# Seed 0 is a plain rectangle. Any other number gives its own outline.
	var script=load("res://Plan.gd")
	var random=RandomNumberGenerator.new()
	random.seed=seed_
	while true:
		var plan=script.new()
		plan.area=dims
		plan.doors=entrances.duplicate()
		plan.fill(Rect2i(Vector2i.ZERO,dims),finish)
		if seed_==0: return plan
		var before=plan.cells.size()
		var corners=range(4)
		for n in random.randi_range(1,3):
			var corner=corners.pop_at(random.randi()%corners.size())
			var bite=Vector2i(random.randi_range(2,maxi(2,dims.x/3)),random.randi_range(2,maxi(2,dims.y/2-1)))
			plan.erase(Rect2i(Vector2i(dims.x-bite.x if corner%2 else 0,dims.y-bite.y if corner>1 else 0),bite))
		for n in random.randi_range(1,2):
			var deep=random.randi_range(2,SPARE-1)
			if random.randf()<.5:
				var wide=random.randi_range(3,dims.x/2)
				plan.fill(Rect2i(random.randi_range(0,dims.x-wide),-deep,wide,deep),finish)
			else:
				var tall=random.randi_range(3,dims.y-2)
				plan.fill(Rect2i(-deep if random.randf()<.5 else dims.x,random.randi_range(0,dims.y-tall-1),deep,tall),finish)
		var share=plan.cells.size()/float(before)
		if plan.sound() and share>.92 and share<1.18 and plan.roomy(): return plan

static func edge(a,b):
	# The wall line between two neighbouring tiles. z is 0 beside, 1 below.
	return Vector3i(mini(a.x,b.x),mini(a.y,b.y),0 if a.y==b.y else 1)

static func sides_of(e):
	var a=Vector2i(e.x,e.y)
	return [a,a+(Vector2i.RIGHT if e.z==0 else Vector2i.DOWN)]

func land(): return Rect2i(-SPARE,-SPARE,area.x+SPARE*2,area.y+SPARE)

func has(cell): return cells.has(cell)

func passable(a,b): return cells.has(b) and inner.get(edge(a,b),0)!=WALL

func fill(rect,finish):
	rect=rect.intersection(land())
	for x in range(rect.position.x,rect.end.x):
		for y in range(rect.position.y,rect.end.y):
			if not cells.has(Vector2i(x,y)): cells[Vector2i(x,y)]=finish

func erase(rect):
	for x in range(rect.position.x,rect.end.x):
		for y in range(rect.position.y,rect.end.y):
			if not guarded(Vector2i(x,y)): cells.erase(Vector2i(x,y))
	tidy()

func guarded(cell):
	# The entrance and the tiles around it stay, so visitors can always get in.
	return doors.any(func(d): return absi(d.x-cell.x)<2 and absi(d.y-cell.y)<2)

func tidy():
	for e in inner.keys():
		if not sides_of(e).all(has): inner.erase(e)

func reach(from,through_doorways=true):
	var found={from:true}
	var queue=[from]
	for cell in queue:
		for side in SIDES:
			var next=cell+side
			if found.has(next) or not passable(cell,next): continue
			if not through_doorways and inner.has(edge(cell,next)): continue
			found[next]=true
			queue.append(next)
	return found

func sound(): return reach(doors[0]).size()==cells.size()

func roomy():
	# No random outline leaves a passage one tile wide.
	for cell in cells:
		if not ((cells.has(cell+Vector2i.LEFT) or cells.has(cell+Vector2i.RIGHT)) and (cells.has(cell+Vector2i.UP) or cells.has(cell+Vector2i.DOWN))): return false
	return true

func rooms():
	# Groups of tiles separated by walls and doorways.
	var left=cells.duplicate()
	var result=[]
	while left.size():
		var room=reach(left.keys()[0],false)
		for cell in room: left.erase(cell)
		result.append(room)
	return result

func bounds():
	var box=Rect2i(cells.keys()[0],Vector2i.ONE)
	for cell in cells: box=box.merge(Rect2i(cell,Vector2i.ONE))
	return box

func partition(rect,finish,busy={}):
	# A walled room with one doorway. Missing tiles are built.
	rect=rect.intersection(land())
	fill(rect,finish)
	var best=[]
	var has_door=false
	for side in SIDES:
		var line=[]
		for x in range(rect.position.x,rect.end.x):
			for y in range(rect.position.y,rect.end.y):
				var cell=Vector2i(x,y)
				var next=cell+side
				if rect.has_point(next):
					inner.erase(edge(cell,next))
				elif cells.has(next):
					if inner.get(edge(cell,next),0)==DOORWAY: has_door=true
					else: inner[edge(cell,next)]=WALL
					line.append([cell,next])
		var clear=line.filter(func(pair): return not busy.has(pair[0]) and not busy.has(pair[1]))
		if clear.size(): line=clear
		if line.size()>best.size(): best=line
	if best.size() and not has_door:
		var pair=best[best.size()/2]
		inner[edge(pair[0],pair[1])]=DOORWAY

func changes(from):
	# What it takes to turn another plan into this one.
	var c={"added":0,"removed":0,"walls":0,"doorways":0,"cleared":0,"floors":0}
	for cell in cells:
		if not from.cells.has(cell): c.added+=1
		elif from.cells[cell]!=cells[cell]: c.floors+=1
	for cell in from.cells: c.removed+=int(not cells.has(cell))
	for e in inner:
		if from.inner.get(e,0)!=inner[e]: c["walls" if inner[e]==WALL else "doorways"]+=1
	for e in from.inner:
		if not inner.has(e) and sides_of(e).all(has): c.cleared+=1
	c.cost=0
	for key in RATES: c.cost+=c[key]*RATES[key]
	# Outside walls cannot move while visitors are inside.
	var outside=c.added+c.removed
	c.days=0 if outside==0 else mini(4,1+(outside-1)/12)
	return c

func copy(): return load("res://Plan.gd").restore(save())

func save(): return [area,doors.duplicate(),cells.duplicate(),inner.duplicate()]

static func restore(data):
	var plan=load("res://Plan.gd").new()
	plan.area=data[0]
	plan.doors=data[1].duplicate()
	plan.cells=data[2].duplicate()
	plan.inner=data[3].duplicate()
	return plan
