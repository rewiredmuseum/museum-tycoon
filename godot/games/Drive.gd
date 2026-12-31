extends "res://games/Cabinet.gd"
var me=0.0           # -1 and 1 are the edges of the road.
var speed=0.0
var far=0.0
var traffic=[]       # [distance ahead, lane]
var next=0.0
var safe=0.0

func setup():
	goal=60
	me=0
	speed=0
	far=0
	traffic=[]
	next=1.5
	safe=1

func bend(at): return sin(at*.011)*.55+sin(at*.004)*.6

func step(dt):
	safe-=dt
	speed=move_toward(speed,(26.0+minf(far*.02,14))*pace(),12*dt)
	if absf(me)>1.05: speed=minf(speed,10)
	far+=speed*dt
	me=clampf(me+(stick().x*1.7-bend(far)*speed*.018)*dt,-1.5,1.5)
	next-=dt
	if next<=0:
		next=randf_range(.9,1.7)
		traffic.append([95.0,[-.62,0.0,.62].pick_random()])
	for car in traffic.duplicate():
		car[0]-=speed*.75*dt
		if car[0]<4.5 and car[0]>1 and absf(car[1]-me)<.36 and safe<=0:
			lose()
			speed=4
			safe=1.6
			traffic.erase(car)
		elif car[0]<.5: traffic.erase(car)
	if int(far/10)>score: add(int(far/10)-score)

func road(ahead):
	# Screen height, half width and centre for a point on the road.
	var scale=5.0/(ahead+5)
	return [150+scale*270,scale*300,W/2+bend(far+ahead)*(1-scale)*260-me*scale*240]

func paint():
	draw_rect(Rect2(0,0,W,152),Color("241c46"))
	draw_circle(Vector2(W/2-bend(far)*60,130),46,GOLD)
	draw_rect(Rect2(0,150,W,H-150),Color("183a33"))
	for i in range(46,0,-1):
		var a=road(pow(i/46.0,2.2)*150)
		var b=road(pow((i-1)/46.0,2.2)*150)
		var stripe=int(floor((far+pow(i/46.0,2.2)*150)/6))%2==0
		for band in [[1.1,RED if stripe else WHITE],[1.0,Color("343d4b") if stripe else Color("3b4555")]]:
			draw_colored_polygon(PackedVector2Array([Vector2(a[2]-a[1]*band[0],a[0]),Vector2(a[2]+a[1]*band[0],a[0]),Vector2(b[2]+b[1]*band[0],b[0]+1),Vector2(b[2]-b[1]*band[0],b[0]+1)]),band[1])
	var cars=traffic.duplicate()
	cars.sort_custom(func(a,b): return a[0]>b[0])
	for car in cars:
		var r=road(car[0])
		var at=Vector2(r[2]+car[1]*r[1]*.8,r[0])
		var big=r[1]*.42
		draw_rect(Rect2(at+Vector2(-big/2,-big*.55),Vector2(big,big*.5)),BLUE)
		draw_rect(Rect2(at+Vector2(-big*.35,-big*.8),Vector2(big*.7,big*.3)),INK)
	if safe<=0 or int(clock*8)%2:
		var at=Vector2(W/2+stick().x*6,H-18)
		block(at,Vector2(104,36),RED)
		block(at-Vector2(0,26),Vector2(70,20),INK)
		for x in [-40,40]:
			block(at+Vector2(x,-4),Vector2(16,8),GOLD)
			block(at+Vector2(x,17),Vector2(20,12),Color.BLACK)
	words(Vector2(W/2,24),"%d km/h"%int(speed*6),15,WHITE,true)
