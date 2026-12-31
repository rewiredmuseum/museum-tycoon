extends "res://games/Cabinet.gd"
var rockets=[]       # [start, position, movement]
var blasts=[]        # [position, age]
var shells=[]        # [position, target]
var next=0.0

func setup():
	goal=20
	rockets=[]
	blasts=[]
	shells=[]
	next=.8

func click(at):
	if shells.size()<4:
		shells.append([Vector2(W/2,388),Vector2(at.x,minf(at.y,360))])
		beep(560,.05)

func step(dt):
	next-=dt
	if next<=0:
		next=maxf(.55,randf_range(1.3,2.1)-score*.02)/pace()
		var from=Vector2(randf()*W,30)
		rockets.append([from,from,(Vector2(randf_range(40,W-40),398)-from).normalized()*(48+score*.9)*pace()])
	for s in shells.duplicate():
		s[0]=s[0].move_toward(s[1],560*dt)
		if s[0]==s[1]:
			shells.erase(s)
			blasts.append([s[1],0.0])
			beep(160,.12)
	for b in blasts: b[1]+=dt
	blasts=blasts.filter(func(b): return b[1]<1.1)
	for r in rockets.duplicate():
		r[1]+=r[2]*dt
		if blasts.any(func(b): return b[0].distance_to(r[1])<reach(b)):
			rockets.erase(r)
			add()
		elif r[1].y>394:
			rockets.erase(r)
			lose()

func reach(b): return sin(b[1]/1.1*PI)*(52 if easy else 42)

func paint():
	draw_rect(Rect2(0,398,W,22),Color("75473f"))
	for i in 5:
		if i<lives: draw_circle(Vector2(80+i*120,398),18,TEAL)
	draw_rect(Rect2(0,406,W,14),Color("75473f"))
	block(Vector2(W/2,392),Vector2(16,20),WHITE)
	for r in rockets:
		draw_line(r[0],r[1],Color(RED,.5),1.5)
		draw_circle(r[1],3.5,WHITE)
	for s in shells: draw_circle(s[0],3,GOLD)
	for b in blasts: draw_circle(b[0],reach(b),Color(GOLD,.7))
	var at=aim()
	draw_line(at-Vector2(9,0),at+Vector2(9,0),WHITE,1.5)
	draw_line(at-Vector2(0,9),at+Vector2(0,9),WHITE,1.5)
