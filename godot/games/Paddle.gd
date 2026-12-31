extends "res://games/Cabinet.gd"
var me=210.0
var them=210.0
var ball=Vector2()
var way=Vector2()

func setup():
	goal=5
	me=H/2
	them=H/2
	serve(1)

func serve(side):
	ball=Vector2(W/2,H/2)
	way=Vector2(side*250,randf_range(-120,120))*pace()

func step(dt):
	me=clampf(me+stick().y*380*dt,60,H-34)
	them=clampf(move_toward(them,ball.y,(150 if easy else 205)*dt),60,H-34)
	ball+=way*dt
	if ball.y<34 or ball.y>H-8:
		ball.y=clampf(ball.y,34,H-8)
		way.y*=-1
		beep(260)
	for side in [[36,me,1],[W-36,them,-1]]:
		if absf(ball.x-side[0])<13 and absf(ball.y-side[1])<40 and signf(way.x)!=side[2]:
			way.x=side[2]*minf(absf(way.x)*1.06,620)
			way.y=(ball.y-side[1])*9.5+randf_range(-20,20)
			beep(480)
	if ball.x>W+10:
		add()
		beep(760,.14)
		serve(-1)
	elif ball.x<-10:
		lose()
		serve(1)

func paint():
	for i in 13: block(Vector2(W/2,46+i*30),Vector2(4,16),Color(WHITE,.3))
	block(Vector2(36,me),Vector2(12,66),TEAL)
	block(Vector2(W-36,them),Vector2(12,66),RED)
	block(ball,Vector2(12,12),WHITE)
