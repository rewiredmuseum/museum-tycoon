extends "res://games/Cabinet.gd"
const GRID=Vector2i(32,19)
var body=[]
var way=Vector2i.RIGHT
var turns=[]
var chip=Vector2i()
var wait=0.0

func setup():
	goal=10
	start()

func start():
	body=[Vector2i(8,9),Vector2i(7,9),Vector2i(6,9)]
	way=Vector2i.RIGHT
	turns=[]
	wait=.6
	drop()

func drop():
	chip=body[0]
	while chip in body: chip=Vector2i(randi_range(1,GRID.x-2),randi_range(1,GRID.y-2))

func press(key):
	var next={KEY_LEFT:Vector2i.LEFT,KEY_RIGHT:Vector2i.RIGHT,KEY_UP:Vector2i.UP,KEY_DOWN:Vector2i.DOWN}.get(key)
	if next==null: return
	var last=turns.back() if turns.size() else way
	if next!=-last and next!=last and turns.size()<3: turns.append(next)

func step(dt):
	wait-=dt
	if wait>0: return
	wait+=maxf(.07,.15-score*.003)/pace()
	if turns.size(): way=turns.pop_front()
	var head=body[0]+way
	if not Rect2i(Vector2i.ZERO,GRID).has_point(head) or head in body.slice(0,-1):
		lose()
		start()
		return
	body.push_front(head)
	if head==chip:
		add()
		beep(620)
		drop()
	else: body.pop_back()

func paint():
	draw_rect(Rect2(0,32,640,384),Color("132436"))
	for i in body.size(): draw_rect(Rect2(Vector2(body[i])*20+Vector2(1,33),Vector2(18,18)),TEAL if i==0 else GREEN)
	draw_rect(Rect2(Vector2(chip)*20+Vector2(3,35),Vector2(14,14)),GOLD)
