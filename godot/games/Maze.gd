extends "res://games/Cabinet.gd"
# The night guard collects lost microchips and avoids the cleaning robots.
const GRID=Vector2i(19,11)
var walls={}
var chips={}
var me=Vector2i()
var from=Vector2i()
var way=Vector2i.ZERO
var want=Vector2i.ZERO
var walk=0.0
var robots=[]        # [cell, previous cell, progress]
var safe=0.0

func setup():
	goal=100
	build()
	home()

func build():
	walls={}
	chips={}
	for x in range(1,GRID.x,2):
		for y in range(1,GRID.y,2):
			walls[Vector2i(x,y)]=true
			if (x/2+y/2)%3==0 and x+1<GRID.x-1: walls[Vector2i(x+1,y)]=true
	for x in GRID.x:
		for y in GRID.y:
			if not walls.has(Vector2i(x,y)): chips[Vector2i(x,y)]=true

func home():
	me=Vector2i(8,GRID.y-1)
	from=me
	way=Vector2i.ZERO
	want=way
	safe=1.5
	robots=[]
	for i in (2 if easy else 3): robots.append([[Vector2i(0,0),Vector2i(GRID.x-1,0),Vector2i(8,0)][i],Vector2i(-1,-1),0.0])

func open(cell): return Rect2i(Vector2i.ZERO,GRID).has_point(cell) and not walls.has(cell)

func press(key):
	want={KEY_LEFT:Vector2i.LEFT,KEY_RIGHT:Vector2i.RIGHT,KEY_UP:Vector2i.UP,KEY_DOWN:Vector2i.DOWN}.get(key,want)

func step(dt):
	safe-=dt
	walk+=dt*6.5
	if walk>=1 or way==Vector2i.ZERO:
		walk=0
		from=me
		if chips.erase(me):
			add()
			beep(500+score%2*90,.03)
			if chips.is_empty(): build()
		if want!=Vector2i.ZERO and open(me+want): way=want
		if way!=Vector2i.ZERO and open(me+way): me+=way
		else: way=Vector2i.ZERO
	for r in robots:
		r[2]+=dt*4.4*pace()
		if r[2]>=1:
			r[2]=0
			var ways=[Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT].filter(func(w): return open(r[0]+w) and r[0]+w!=r[1])
			ways.shuffle()
			if randf()<.55: ways.sort_custom(func(a,b): return (r[0]+a-me).length_squared()<(r[0]+b-me).length_squared())
			var old=r[0]
			r[0]+=ways[0] if ways.size() else r[1]-r[0]
			r[1]=old
		if safe<=0 and place(r[0],r[1],r[2]).distance_to(place(me,from,walk))<20:
			lose()
			home()
			return

func place(cell,previous,part):
	if previous.x<0: previous=cell
	return Vector2(previous).lerp(Vector2(cell),part)*33+Vector2(23,50)

func paint():
	for w in walls: block(Vector2(w)*33+Vector2(23,50),Vector2(33,33),Color("2c4a66"))
	for c in chips: block(Vector2(c)*33+Vector2(23,50),Vector2(6,6),GOLD)
	for r in robots:
		var at=place(r[0],r[1],r[2])
		block(at,Vector2(22,18),RED)
		block(at+Vector2(0,-3),Vector2(14,5),WHITE)
		block(at+Vector2(0,11),Vector2(26,5),Color("8d3a30"))
	if safe<=0 or int(clock*8)%2:
		var at=place(me,from,walk)
		draw_circle(at,11,TEAL)
		block(at-Vector2(0,9),Vector2(24,5),BLUE)
