extends "res://games/Cabinet.gd"
# Carry the exhibit across the service road to the museum.
const LANES=[[1,95,150],[2,-110,190],[3,75,130],[5,-105,170],[6,130,230],[7,-85,140]]    # row, speed, gap
var me=Vector2(8,9)
var wait_bot=0.0     # Used by the automatic test player.

func setup():
	goal=4
	me=Vector2(8,9)

func cars(lane):
	var result=[]
	var gap=LANES[lane][2]*(1.35 if easy else 1.2)
	var run=ceili((W+gap)/gap)*gap
	for i in ceili((W+gap)/gap): result.append(fposmod(i*gap+clock*LANES[lane][1]*pace()+lane*57,run)-50)
	return result

func press(key):
	var way={KEY_LEFT:Vector2.LEFT,KEY_RIGHT:Vector2.RIGHT,KEY_UP:Vector2.UP,KEY_DOWN:Vector2.DOWN}.get(key)
	if way==null: return
	me=(me+way).clamp(Vector2(0,0),Vector2(15,9))
	beep(420,.03)
	if me.y==0:
		add()
		beep(780,.14)
		me=Vector2(8,9)

func struck(at):
	for i in LANES.size():
		if LANES[i][0]==int(at.y) and cars(i).any(func(x): return absf(x-(at.x*40+20))<34): return true
	return false

func step(_dt):
	if struck(me):
		me=Vector2(8,9)
		lose()

func paint():
	for y in 10:
		var road=y in [1,2,3,5,6,7]
		draw_rect(Rect2(0,30+y*38,W,38),Color("2a3340") if road else (Color("974f49") if y==0 else Color("3f7a52")))
		if road:
			for x in 11: draw_rect(Rect2(x*64,29+y*38,26,2),Color(WHITE,.25))
	words(Vector2(W/2,56),"MUSEUM",18,GOLD,true)
	for i in LANES.size():
		var y=49+LANES[i][0]*38
		for x in cars(i):
			block(Vector2(x,y),Vector2(52,24),[RED,BLUE,GOLD,TEAL,GREEN,RED][i])
			block(Vector2(x+(8 if LANES[i][1]>0 else -8),y),Vector2(16,18),INK)
	block(me*Vector2(40,38)+Vector2(20,49),Vector2(24,26),WHITE)
	block(me*Vector2(40,38)+Vector2(20,45),Vector2(14,10),TEAL)
