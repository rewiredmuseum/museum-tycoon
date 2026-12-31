extends "res://games/Cabinet.gd"
const KEYS=[KEY_LEFT,KEY_UP,KEY_DOWN,KEY_RIGHT]
const WAYS=[Vector2.LEFT,Vector2.UP,Vector2.DOWN,Vector2.RIGHT]
var moves=[]
var at=0
var left=0.0
var limit=1.0
var punch=0.0

func setup():
	goal=6
	fresh()

func fresh():
	moves=[]
	for i in mini(3+score/2,8): moves.append(randi()%4)
	at=0
	limit=(1.4+moves.size()*.62)/pace()
	left=limit

func press(key):
	var i=KEYS.find(key)
	if i<0: return
	if i==moves[at]:
		at+=1
		punch=.15
		beep(400+at*70)
		if at==moves.size():
			add()
			fresh()
	else:
		lose()
		fresh()

func step(dt):
	punch-=dt
	left-=dt
	if left<=0:
		lose()
		fresh()

func arrow(centre,way,color):
	var side=way.orthogonal()
	draw_colored_polygon(PackedVector2Array([centre+way*20,centre+side*18-way*4,centre-side*18-way*4]),color)
	block(centre-way*12,Vector2(14,14)+way.abs()*4,color)

func fighter(x,side,color,reach):
	draw_circle(Vector2(x,250),16,Color("fabf8e"))
	block(Vector2(x,295),Vector2(34,56),color)
	for leg in [-10,10]: block(Vector2(x+leg,342),Vector2(12,40),INK.lightened(.35))
	block(Vector2(x+side*(24+reach/2),284),Vector2(26+reach,11),Color("fabf8e"))

func paint():
	draw_rect(Rect2(0,362,W,58),Color("75473f"))
	fighter(260,1,TEAL,36 if punch>0 else 0)
	fighter(370+(8 if punch>0 else 0),-1,RED,0)
	for i in moves.size(): arrow(Vector2(W/2+(i-(moves.size()-1)/2.0)*62,120),WAYS[moves[i]],GREEN if i<at else WHITE)
	draw_rect(Rect2(120,176,400,8),Color(WHITE,.2))
	draw_rect(Rect2(120,176,400*maxf(0,left/limit),8),GOLD)
