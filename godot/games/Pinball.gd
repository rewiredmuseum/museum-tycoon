extends "res://games/Cabinet.gd"
const LEFT=170.0
const RIGHT=470.0
const R=8.0
const BUMPERS=[[Vector2(255,130),24.0],[Vector2(385,130),24.0],[Vector2(320,205),26.0]]
const RAILS=[[Vector2(170,60),Vector2(215,30)],[Vector2(425,30),Vector2(470,60)],[Vector2(170,300),Vector2(222,356)],[Vector2(470,300),Vector2(418,356)]]
var accent=TEAL
var ball=Vector2()
var way=Vector2()
var bats=[]          # [pivot, side, angle, turning speed]
var hot=[0.0,0.0,0.0]
var lanes=[false,false,false]
var slow=0.0

func setup():
	goal=300
	bats=[[Vector2(222,360),1,.42,0.0],[Vector2(418,360),-1,.42,0.0]]
	launch()

func launch():
	ball=Vector2(randf_range(230,410),46)
	way=Vector2(randf_range(-130,130),60)
	slow=0

func reach(): return 76.0 if easy else 71.0

func tip(bat): return bat[0]+Vector2(cos(bat[2])*bat[1],sin(bat[2]))*reach()

func pressed(side):
	if pilot!=null: return pilot.x==side or pilot.y<0
	return stick().x==side or Input.is_physical_key_pressed(KEY_UP)

func press(key):
	if key in [KEY_LEFT,KEY_RIGHT,KEY_UP]: beep(120,.03)
	if key==KEY_SPACE: way+=Vector2(randf_range(-90,90),-70)

func bounce(point,radius,spring,surface=Vector2.ZERO):
	var gap=ball-point
	if gap.length()>=R+radius or gap==Vector2.ZERO: return false
	var normal=gap.normalized()
	ball=point+normal*(R+radius)
	var into=(way-surface).dot(normal)
	if into<0: way-=normal*into*(1+spring)
	return true

func step(dt):
	var part=dt/10
	for i in 10:
		for bat in bats:
			var old=bat[2]
			bat[2]=move_toward(bat[2],-.5 if pressed(-bat[1]) else .42,(17 if pressed(-bat[1]) else 9)*part)
			bat[3]=(bat[2]-old)/part
		way.y+=430*pace()*part
		way=way.limit_length(720)
		ball+=way*part
		if ball.x<LEFT+R or ball.x>RIGHT-R:
			way.x=absf(way.x)*(.7 if ball.x<LEFT+R else -.7)
			ball.x=clampf(ball.x,LEFT+R,RIGHT-R)
		if ball.y<30+R:
			ball.y=30+R
			way.y=absf(way.y)*.7
		for rail in RAILS: bounce(Geometry2D.get_closest_point_to_segment(ball,rail[0],rail[1]),2,.35)
		for n in 3:
			if bounce(BUMPERS[n][0],BUMPERS[n][1],.5):
				way=(ball-BUMPERS[n][0]).normalized()*maxf(way.length(),310)
				hot[n]=.15
				add(10)
				beep(440+n*110,.05)
		for bat in bats:
			var point=Geometry2D.get_closest_point_to_segment(ball,bat[0],tip(bat))
			var arm=point-bat[0]
			# The surface moves with the bat, so a flip throws the ball.
			bounce(point,6,.3,Vector2(-sin(bat[2])*bat[1],cos(bat[2]))*bat[3]*arm.length())
	for n in 3:
		hot[n]-=dt
		if not lanes[n] and ball.distance_to(Vector2(250+n*70,72))<16:
			lanes[n]=true
			add(20)
			beep(780,.08)
			if lanes.all(func(x): return x):
				lanes=[false,false,false]
				add(50)
	slow=slow+dt if way.length()<25 else 0.0
	if slow>1.2:
		way=Vector2(randf_range(-160,160),-220)
		slow=0
	if ball.y>H+20:
		lose()
		launch()

func paint():
	draw_rect(Rect2(LEFT-10,20,RIGHT-LEFT+20,H-20),accent.darkened(.3))
	draw_rect(Rect2(LEFT,30,RIGHT-LEFT,H-30),Color("16263a"))
	for n in 3: draw_circle(Vector2(250+n*70,72),7,GOLD if lanes[n] else Color(GOLD,.25))
	for rail in RAILS: draw_line(rail[0],rail[1],accent,5,true)
	for n in 3:
		draw_circle(BUMPERS[n][0],BUMPERS[n][1],WHITE if hot[n]>0 else accent)
		draw_circle(BUMPERS[n][0],BUMPERS[n][1]*.6,RED if hot[n]>0 else INK)
	for bat in bats:
		draw_line(bat[0],tip(bat),WHITE,12,true)
		for point in [bat[0],tip(bat)]: draw_circle(point,6,WHITE)
	draw_circle(ball,R,Color("dfe6ee"))
	draw_circle(ball-Vector2(2,3),2.5,Color.WHITE)
