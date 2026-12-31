extends "res://games/Cabinet.gd"
# Follow the drifting station until the picture locks.
var dial=.2
var station=.6
var aimed=.6
var signal_=0.0
var left=0.0
var stage=0

func setup():
	goal=3
	stage=0
	channel()

func channel():
	stage+=1
	station=randf_range(.15,.85)
	aimed=station
	signal_=0
	left=(22-minf(stage,8))/pace()

func near(): return absf(dial-station)<(.055 if easy else .04)

func step(dt):
	left-=dt
	if absf(station-aimed)<.01: aimed=randf_range(.08,.92)
	station=move_toward(station,aimed,(.06+stage*.012)*pace()*dt)
	dial=clampf(dial+stick().x*.36*dt,0,1)
	signal_=clampf(signal_+(.17 if near() else -.07)*dt,0,1)
	if signal_>=1:
		add()
		beep(660,.2)
		channel()
	elif left<=0:
		lose()
		channel()

func paint():
	var screen=Rect2(170,50,300,220)
	draw_rect(screen.grow(16),Color("854630"))
	var clear=clampf(1-absf(dial-station)*5,0,1)
	for i in 7: draw_rect(Rect2(170+i*300/7.0,50,300/7.0+1,220),Color(["eeeeee","e9d963","54d7d1","5ac070","c863a4","db5855","4257ba"][i]))
	for i in int(520*(1-clear*.96)):
		var v=randf()
		draw_rect(Rect2(170+randf()*286,50+randf()*212,14,8),Color(v,v,v,.9))
	words(Vector2(W/2,308),"Hold the signal   %d%%     •     %ds"%[signal_*100,ceili(left)],16,GREEN if near() else WHITE,true)
	draw_rect(Rect2(70,330,500,12),Color(WHITE,.18))
	draw_rect(Rect2(70,330,500*signal_,12),GREEN)
	for i in 21: draw_line(Vector2(70+i*25,368),Vector2(70+i*25,378 if i%5 else 386),WHITE,1.5)
	block(Vector2(70+dial*500,376),Vector2(5,34),RED)
