extends "res://games/Cabinet.gd"
# Keep the bird in the frame and press when the picture is sharp.
var bird=Vector2()
var way=Vector2()
var turn=0.0
var shutter=0.0
var note=""

func setup():
	goal=6
	note=""
	fly()

func fly():
	bird=Vector2(randf_range(120,W-120),randf_range(100,H-90))
	way=Vector2.from_angle(randf()*TAU)*110*pace()

func blur(): return absf(sin(clock*1.7*pace()))

func sharp(): return blur()<(.34 if easy else .24)

func step(dt):
	shutter-=dt
	turn-=dt
	if turn<=0:
		turn=randf_range(.7,1.5)
		way=way.rotated(randf_range(-1.1,1.1)).normalized()*(110+score*8)*pace()
	bird+=way*dt
	if bird.x<50 or bird.x>W-50: way.x=absf(way.x)*(1 if bird.x<50 else -1)
	if bird.y<70 or bird.y>H-50: way.y=absf(way.y)*(1 if bird.y<70 else -1)

func snap():
	if shutter>0: return
	shutter=.7
	beep(900,.03)
	var off=(bird-aim()).abs()
	if off.x>70 or off.y>48:
		note="Out of frame"
		lose()
	elif not sharp():
		note="Blurred"
		lose()
	else:
		note="Perfect!"
		add()
		fly()

func click(_at): snap()

func press(key):
	if key==KEY_SPACE: snap()

func paint():
	draw_rect(Rect2(0,0,W,H),Color("6fa9cf"))
	draw_rect(Rect2(0,330,W,90),Color("4f8a5b"))
	var haze=blur()
	for i in (1 if sharp() else 5):
		var at=bird+Vector2(i-2,(i*3)%5-2)*haze*9*(0 if sharp() else 1)
		var ink=Color("2b2f45",1.0 if sharp() else .28)
		var flap=sin(clock*12)*13
		draw_circle(at,12,ink)
		draw_colored_polygon(PackedVector2Array([at,at+Vector2(-30,-flap-6),at+Vector2(-9,8)]),ink)
		draw_colored_polygon(PackedVector2Array([at,at+Vector2(30,-flap-6),at+Vector2(9,8)]),ink)
	var c=GREEN if sharp() else WHITE
	draw_rect(Rect2(aim()-Vector2(70,48),Vector2(140,96)),c,false,3)
	draw_rect(Rect2(220,H-26,200,10),Color(INK,.5))
	draw_rect(Rect2(220,H-26,200*(1-haze),10),c)
	draw_rect(Rect2(0,0,W,30),Color(INK,.8))
	if shutter>0:
		if shutter>.6: draw_rect(Rect2(0,0,W,H),Color(WHITE,.7))
		words(Vector2(W/2,110),note,24,INK,true)
