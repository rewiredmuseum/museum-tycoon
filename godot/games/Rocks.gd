extends "res://games/Cabinet.gd"
var ship=Vector2()
var drift=Vector2()
var angle=0.0
var rocks=[]         # [position, movement, size]
var shots=[]         # [position, movement, life]
var cool=0.0
var safe=0.0

func setup():
	goal=20
	rocks=[]
	shots=[]
	reset_ship()
	field()

func reset_ship():
	ship=Vector2(W/2,H/2)
	drift=Vector2.ZERO
	angle=-PI/2
	safe=2.5

func field():
	for i in 4: rocks.append([Vector2([0,W].pick_random(),randf()*H),Vector2.from_angle(randf()*TAU)*55*pace(),34.0])

func shoot():
	if cool>0: return
	cool=.22
	shots.append([ship+Vector2.from_angle(angle)*16,Vector2.from_angle(angle)*430,1.0])
	beep(620,.04)

func press(key):
	if key==KEY_SPACE: shoot()

func click(_at): shoot()

func step(dt):
	cool-=dt
	safe-=dt
	if fire(): shoot()
	angle+=stick().x*4.2*dt
	if stick().y<0: drift+=Vector2.from_angle(angle)*260*dt
	drift=(drift*(1-.5*dt)).limit_length(300)
	ship=(ship+drift*dt).posmodv(Vector2(W,H))
	for s in shots:
		s[0]=(s[0]+s[1]*dt).posmodv(Vector2(W,H))
		s[2]-=dt
	shots=shots.filter(func(s): return s[2]>0)
	for r in rocks: r[0]=(r[0]+r[1]*dt).posmodv(Vector2(W,H))
	for r in rocks.duplicate():
		for s in shots:
			if s[0].distance_to(r[0])<r[2]+3:
				shots.erase(s)
				rocks.erase(r)
				if r[2]>14:
					for i in 2: rocks.append([r[0],Vector2.from_angle(randf()*TAU)*randf_range(60,105)*pace(),r[2]*.58])
				add()
				beep(180,.09)
				break
		if safe<=0 and r[0].distance_to(ship)<r[2]+9:
			lose()
			reset_ship()
	if rocks.is_empty(): field()

func paint():
	for r in rocks:
		var line=PackedVector2Array()
		for i in 10: line.append(r[0]+Vector2.from_angle(i*TAU/9)*r[2]*(1-.18*sin(i%9*2.4+r[2])))
		draw_polyline(line,WHITE,2,true)
	for s in shots: draw_circle(s[0],2.5,GOLD)
	if safe<=0 or int(clock*8)%2:
		var line=PackedVector2Array()
		for part in [[0,15],[2.5,13],[PI,5],[-2.5,13],[0,15]]: line.append(ship+Vector2.from_angle(angle+part[0])*part[1])
		draw_polyline(line,TEAL,2,true)
