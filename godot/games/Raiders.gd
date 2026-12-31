extends "res://games/Cabinet.gd"
var ship=320.0
var fleet=[]
var side=1
var shots=[]
var bombs=[]
var cool=0.0
var wave=0

func setup():
	goal=32
	wave=0
	shots=[]
	bombs=[]
	ship=W/2
	muster()

func muster():
	fleet=[]
	wave+=1
	for x in 8:
		for y in 4: fleet.append(Vector2(90+x*50,64+y*34))

func shoot():
	if cool>0 or shots.size()>3: return
	cool=.28
	shots.append(Vector2(ship,372))
	beep(680,.04)

func press(key):
	if key==KEY_SPACE: shoot()

func click(_at): shoot()

func step(dt):
	cool-=dt
	if fire(): shoot()
	ship=clampf(ship+stick().x*330*dt,24,W-24)
	var speed=(18+wave*8+(32-fleet.size())*2.2)*pace()
	var turn=false
	for i in fleet.size():
		fleet[i].x+=side*speed*dt
		if fleet[i].x<22 or fleet[i].x>W-22: turn=true
	if turn:
		side*=-1
		for i in fleet.size(): fleet[i]+=Vector2(side*3,9)
	if fleet.size() and bombs.size()<6 and randf()<dt*(.8+wave*.25)*pace(): bombs.append(fleet.pick_random())
	for shot in shots.duplicate():
		var i=shots.find(shot)
		shots[i].y-=460*dt
		var hit=fleet.filter(func(f): return absf(f.x-shot.x)<17 and absf(f.y-shot.y)<14)
		if hit.size():
			fleet.erase(hit[0])
			shots.remove_at(i)
			add()
			beep(220,.07)
		elif shot.y<30: shots.remove_at(i)
	for bomb in bombs.duplicate():
		var i=bombs.find(bomb)
		bombs[i].y+=190*pace()*dt
		if absf(bomb.x-ship)<18 and absf(bomb.y-388)<14:
			bombs.clear()
			lose()
			break
		elif bomb.y>H: bombs.remove_at(i)
	if fleet.is_empty(): muster()
	elif fleet.any(func(f): return f.y>366):
		lose()
		muster()

func paint():
	for f in fleet:
		var c=[RED,GOLD,GREEN,BLUE][int(f.y/34)%4]
		block(f,Vector2(24,10),c)
		block(f+Vector2(0,-7),Vector2(12,6),c)
		var leg=3*signf(sin(clock*6))
		for x in [-9,9]: block(f+Vector2(x+leg,9),Vector2(5,7),c)
	for s in shots: block(s,Vector2(3,14),WHITE)
	for b in bombs: block(b,Vector2(5,11),RED)
	draw_colored_polygon(PackedVector2Array([Vector2(ship-18,400),Vector2(ship,376),Vector2(ship+18,400)]),TEAL)
