# Run with godot --headless --script tests/games.gd
# Add names after -- to test only those games, for example: -- Paddle Snake
# A simple computer player must reach the target in every mini-game.
extends SceneTree
const Index=preload("res://games/Index.gd")

func _initialize():
	run.call_deferred()

func way(v): return KEY_LEFT if v==Vector2i.LEFT else KEY_RIGHT if v==Vector2i.RIGHT else KEY_UP if v==Vector2i.UP else KEY_DOWN

func path(from,goals,open):
	# First step from a cell to the nearest goal.
	var queue=[from]
	var first={from:Vector2i.ZERO}
	for cell in queue:
		if goals.has(cell) and cell!=from: return first[cell]
		for d in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
			if first.has(cell+d) or not open.call(cell+d): continue
			first[cell+d]=d if cell==from else first[cell]
			queue.append(cell+d)
	return Vector2i.ZERO

func think(id,g):
	g.pilot=Vector2.ZERO
	match id:
		"Paddle": g.pilot.y=clampf((g.ball.y-30*(1 if g.them<210 else -1)-g.me)/12,-1,1)
		"Bricks": g.pilot.x=clampf((g.ball.x+18*sin(g.clock*3)-g.bat)/10,-1,1)
		"Raiders":
			var danger=g.bombs.filter(func(b): return absf(b.x-g.ship)<30 and b.y>250)
			var target=g.fleet.reduce(func(a,b): return b if absf(b.x-g.ship)<absf(a.x-g.ship) else a)
			g.pilot.x=(1.0 if danger[0].x<g.ship else -1.0) if danger.size() else clampf((target.x+g.side*20-g.ship)/10,-1,1)
			g.shoot()
		"Rocks":
			var near=g.rocks.reduce(func(a,b): return b if b[0].distance_to(g.ship)<a[0].distance_to(g.ship) else a) if g.rocks.size() else null
			if near:
				var turn=angle_difference(g.angle,(near[0]+near[1]*.35-g.ship).angle())
				g.pilot.x=clampf(turn*6,-1,1)
				if absf(turn)<.15: g.shoot()
		"Snake":
			var open=func(c): return Rect2i(Vector2i.ZERO,g.GRID).has_point(c) and c not in g.body
			var d=path(g.body[0],{g.chip:true},open)
			if g.turns.is_empty() and d!=Vector2i.ZERO: g.press(way(d))
		"Hopper":
			if g.wait_bot<=0:
				g.wait_bot=.12
				var danger=func(at,later):
					var now=g.clock
					g.clock+=later
					var hit=g.struck(at)
					g.clock=now
					return hit
				var up=g.me+Vector2.UP
				if not [0.0,.08,.16,.24,.32,.4].any(func(t): return danger.call(up,t)): g.press(KEY_UP)
				elif [.1,.2,.3].any(func(t): return danger.call(g.me,t)) and not [0.0,.1,.2].any(func(t): return danger.call(g.me+Vector2.DOWN,t)): g.press(KEY_DOWN)
			g.wait_bot-=1/60.0
		"Drive":
			var ahead=g.traffic.filter(func(c): return c[0]<30 and c[0]>1)
			var aim=0.0
			if ahead.size(): aim=-.45 if ahead[0][1]>0 else .45 if ahead[0][1]<0 else .55
			g.pilot.x=clampf((aim-g.me)*8,-1,1)
		"Dome":
			if g.shells.is_empty() and g.blasts.is_empty():
				var low=g.rockets.filter(func(r): return r[1].y>90)
				if low.size():
					low.sort_custom(func(a,b): return a[1].y>b[1].y)
					var r=low[0]
					var time=r[1].distance_to(Vector2(320,388))/560+.35
					g.click(r[1]+r[2]*time)
		"Targets":
			for t in g.up:
				if t[2] and t[1]<1.2:
					g.click(t[0])
					break
		"Combo": if g.punch<=0: g.press(g.KEYS[g.moves[g.at]])
		"Echo": if not g.showing and g.glow<=0: g.press([KEY_1,KEY_2,KEY_3,KEY_4][g.tune[g.at]])
		"Snapshot":
			g.pilot_aim=g.bird
			if g.sharp(): g.snap()
		"Tuner": g.pilot.x=clampf((g.station-g.dial)*40,-1,1)
		"Maze":
			if g.walk==0 or g.way==Vector2i.ZERO:
				var close=func(c): return g.robots.any(func(r): return absi(r[0].x-c.x)+absi(r[0].y-c.y)<3)
				var d=path(g.me,g.chips,func(c): return g.open(c) and not close.call(c))
				if d!=Vector2i.ZERO: g.press(way(d))
		"Pinball":
			var near=g.ball.y>325 and g.ball.y<385 and g.way.y>-50
			g.pilot=Vector2((-1 if g.ball.x<320 else 1) if near else 0,0)

func run():
	seed(7)
	var beaten=[]
	var only=OS.get_cmdline_user_args()
	for id in Index.GAMES:
		if only.size() and id not in only: continue
		for easy in [true,false]:
			var wins=0
			var tries=4 if not easy else 3
			var longest=0.0
			for n in tries:
				var g=load("res://games/%s.gd"%id).new()
				g.easy=easy
				root.add_child(g)
				g.set_process(false)
				if id=="Hopper": g.wait_bot=0.0
				var paid=[0]
				g.prize.connect(func(): paid[0]+=1)
				g.begin()
				var time=0.0
				while g.playing and paid[0]==0 and time<180:
					think(id,g)
					g.advance(1/60.0)
					time+=1/60.0
				wins+=paid[0]
				longest=maxf(longest,time)
				# Random play must never fail, and losing must end the game.
				g.begin()
				for i in 600:
					g.pilot=Vector2(randi_range(-1,1),randi_range(-1,1))
					g.pilot_aim=Vector2(randf()*640,randf()*420)
					if g.playing and randf()<.2: g.press(g.HANDLED.pick_random())
					if g.playing and randf()<.05: g.click(g.pilot_aim)
					g.advance(.05)
				while g.playing: g.lose()
				assert(g.over and g.lives<=0)
				g.free()
			print("%s %s: target reached in %d of %d, longest %.0f s"%[id,"beginner" if easy else "challenge",wins,tries,longest])
			if wins==0: beaten.append(id)
	assert(beaten.is_empty())
	if only.size():
		print("PASS: "," ".join(only))
		quit()
		return
	# Opening a game from an exhibit.
	var m=load("res://Museum.tscn").instantiate()
	root.add_child(m)
	m.speed=0
	m.save_path="user://games-test.save"
	for kind in m.DATA:
		for row in m.DATA[kind]:
			var name=row.split("|")[0]
			var o={"id":0 if kind=="Computers" else 1,"level":0,"uses":0,"broken":false,"kind":kind,"name":name,"fact":"x"}
			assert(Index.GAMES.has(Index.pick(o,name)))
	for name in Index.NAMES.keys():
		var o={"id":1,"level":0,"uses":0,"broken":false,"kind":"Arcade","name":name,"fact":"x"}
		m.play(o,Vector2i(2,2))
		for i in 3: await process_frame
		assert(Rect2(0,0,1366,768).encloses(m.popup.get_rect()))
		var g=m.menu.get_child(2)
		g.begin()
		var cash=m.funds
		g.add(g.goal)
		assert(m.funds==cash+25)
		g.begin()
		g.paid=false
		g.add(g.goal+1)
		assert(m.funds==cash+25)
		g.finish()
		assert(m.best[Index.pick(o,name)]>=g.goal+1)
	# Closing the window stops the game.
	m.popup.hide()
	var g=m.menu.get_child(2)
	g.begin()
	for i in 5: await process_frame
	assert(g.clock==0)
	m.save_game()
	m.best={}
	m.load_game()
	assert(m.best.size()>5)
	print("PASS: mini-games, prizes and high scores")
	quit()
