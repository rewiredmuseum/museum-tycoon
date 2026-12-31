extends "res://games/Cabinet.gd"
# Watch the pads, then play the tune back.
const PITCH=[262,330,392,523]
var tune=[]
var at=0
var showing=true
var wait=0.0
var lit=-1
var glow=0.0

func setup():
	goal=6
	tune=[]
	longer()

func longer():
	tune.append(randi()%4)
	replay()

func replay():
	at=0
	showing=true
	wait=.8

func light(i):
	lit=i
	glow=.28
	beep(PITCH[i],.26)

func step(dt):
	glow-=dt
	if glow<=0: lit=-1
	if not showing: return
	wait-=dt
	if wait>0: return
	if at<tune.size():
		light(tune[at])
		at+=1
		wait=.5/pace()
	else:
		at=0
		showing=false

func play(i):
	if showing: return
	light(i)
	if i!=tune[at]:
		lose()
		replay()
		return
	at+=1
	if at==tune.size():
		add()
		longer()

func press(key):
	var i=[KEY_1,KEY_2,KEY_3,KEY_4].find(key)
	if i<0: i=[KEY_LEFT,KEY_UP,KEY_DOWN,KEY_RIGHT].find(key)
	if i>=0: play(i)

func pad(i): return Rect2(56+i*136,130,120,160)

func click(where):
	for i in 4:
		if pad(i).has_point(where): play(i)

func paint():
	words(Vector2(W/2,96),"Listen..." if showing else "Your turn   •   %d of %d"%[at,tune.size()],20,GOLD if showing else TEAL,true)
	for i in 4:
		draw_rect(pad(i),[RED,GOLD,GREEN,BLUE][i].darkened(0.0 if lit==i else .55))
		words(pad(i).get_center()+Vector2(0,8),str(i+1),24,WHITE,true)
