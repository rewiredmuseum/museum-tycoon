extends "res://games/Cabinet.gd"
var bat=320.0
var ball=Vector2()
var way=Vector2()
var bricks={}
var mouse=Vector2()

func setup():
	goal=30
	bat=W/2
	wall()
	serve()

func wall():
	for x in 10:
		for y in 5: bricks[Vector2i(x,y)]=true

func serve():
	ball=Vector2(bat,340)
	way=Vector2(randf_range(-120,120),-290)*pace()

func step(dt):
	var push=stick().x
	if push!=0: bat+=push*460*dt
	elif pilot==null and aim()!=mouse: bat=aim().x
	mouse=aim()
	bat=clampf(bat,50,W-50)
	ball+=way*dt
	if ball.x<8 or ball.x>W-8:
		way.x=absf(way.x)*(1 if ball.x<8 else -1)
		beep(260)
	if ball.y<36: way.y=absf(way.y)
	if way.y>0 and absf(ball.y-388)<12 and absf(ball.x-bat)<56:
		way=Vector2((ball.x-bat)*6.5+randf_range(-35,35),-minf(absf(way.y)*1.02,520))
		beep(420)
	var cell=Vector2i(floori((ball.x-20)/60),floori((ball.y-60)/22))
	if bricks.has(cell):
		bricks.erase(cell)
		way.y*=-1
		add()
		beep(520+cell.y*60)
		if bricks.is_empty(): wall()
	if ball.y>H+10:
		lose()
		serve()

func paint():
	for cell in bricks: draw_rect(Rect2(21+cell.x*60,61+cell.y*22,58,20),[RED,GOLD,GREEN,TEAL,BLUE][cell.y])
	block(Vector2(bat,394),Vector2(96,12),WHITE)
	draw_circle(ball,7,WHITE)
