extends "res://games/Cabinet.gd"
# Red targets score. Museum staff do not.
var up=[]            # [position, time left, is a target]
var next=0.0

func setup():
	goal=15
	up=[]
	next=.5

func step(dt):
	next-=dt
	if next<=0:
		next=randf_range(.6,1.1)/pace()
		var at=Vector2(randi_range(0,5)*98+74,[130,235,340].pick_random())
		if not up.any(func(t): return t[0]==at): up.append([at,maxf(1.0,2.1-score*.03)/pace(),randf()>.25])
	for t in up.duplicate():
		t[1]-=dt
		if t[1]<=0:
			up.erase(t)
			if t[2]: lose()

func click(at):
	beep(200,.05)
	for t in up:
		if t[0].distance_to(at)<34:
			up.erase(t)
			if t[2]:
				add()
				beep(700,.08)
			else: lose()
			return

func paint():
	for y in [130,235,340]: draw_rect(Rect2(0,y+34,W,12),Color("75473f"))
	for t in up:
		if t[2]:
			for ring in [[32,RED],[22,WHITE],[12,RED]]: draw_circle(t[0],ring[0],ring[1])
		else:
			draw_circle(t[0]-Vector2(0,14),14,Color("fabf8e"))
			block(t[0]+Vector2(0,16),Vector2(40,34),BLUE)
			words(t[0]+Vector2(0,21),"STAFF",11,WHITE,true)
	var at=aim()
	draw_arc(at,12,0,TAU,24,TEAL,2)
	draw_circle(at,2,TEAL)
