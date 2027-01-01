# Run with godot --headless --script tests/building.gd
# Floor plans, building works, closures, rooms and the daily report.
extends SceneTree
const Plan=preload("res://Plan.gd")

func _initialize():
	run.call_deferred()

func fits_screen(g):
	for i in 4: await process_frame
	var box=g.popup.get_rect()
	if not Rect2(0,0,1366,768).encloses(box): print("Too big: ",box)
	assert(Rect2(0,0,1366,768).encloses(box))

func mouse(g,cell,down):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	e.position=g.room.camera.unproject_position(Vector3(cell.x-g.area.x/2.0,0,cell.y-g.area.y/2.0))
	g._unhandled_input(e)

func drag(g,tool,a,b):
	g.works.choose(tool)
	mouse(g,a,true)
	mouse(g,b,false)

func run():
	# Random outlines are sound, repeatable and not plain rectangles.
	var g=load("res://Museum.tscn").instantiate()
	root.add_child(g)
	g.save_path="user://building-test.save"
	g.speed=0
	for i in 3:
		var seen={}
		for n in range(1,41):
			var p=Plan.make(g.SIZES[i],g.entrances(i),n)
			assert(p.sound() and p.roomy() and p.doors.all(p.has))
			assert(p.cells.keys().all(func(c): return p.land().has_point(c)))
			assert(p.save()==Plan.make(g.SIZES[i],g.entrances(i),n).save())
			assert(p.cells.size()!=p.bounds().get_area())
			var keys=p.cells.keys()
			keys.sort()
			seen[keys]=true
		assert(seen.size()>35)
	# Inside work: a walled room with one doorway, with the museum still open.
	g.funds=5000
	g.works.open()
	assert(g.works.active and g.works.start.disabled)
	drag(g,"room",Vector2(.5,.5),Vector2(3.5,2.5))
	assert(g.works.draft.rooms().size()==2 and g.works.draft.inner.values().count(Plan.DOORWAY)==1)
	assert(g.plan.inner.is_empty())
	var c=g.works.draft.changes(g.plan)
	assert(c.days==0 and c.walls==6 and c.doorways==1 and c.cost==6*8+20)
	g.works.commit()
	assert(g.funds==5000-c.cost and g.works.job.is_empty() and g.plan.rooms().size()==2)
	assert(g.plan.sound())
	# Visitors go round by the doorway and do not walk through walls.
	var inside=Vector2i(1,1)
	var path=g.route(g.DOOR,[inside],{})
	assert(path.size()>1)
	for i in range(1,path.size()): assert(g.plan.passable(path[i-1],path[i]))
	# A wall with no way in is refused, and undo brings it back.
	g.works.open()
	g.works.choose("wall")
	for e in g.plan.inner:
		if g.plan.inner[e]==Plan.DOORWAY:
			g.works.remember()
			g.works.draft.inner[e]=Plan.WALL
	g.works.refresh()
	assert(g.works.start.disabled and g.works.totals.text.contains("no way in"))
	g.works.step_back()
	assert(g.works.draft.sound())
	# Tables cannot stand across an inside wall.
	var pin={"id":1,"level":0,"broken":false,"uses":0,"turn":0,"kind":"Pinball","name":"T","fact":"x"}
	assert(not g.stands(Vector2i(1,2),pin,0) and g.stands(Vector2i(1,0),pin,0))
	# Flooring changes one room only.
	drag(g,"floor",Vector2(1.5,1.5),Vector2(1.5,1.5))
	assert(g.works.draft.changes(g.plan).floors==12)
	g.works.close()
	assert(g.plan.changes(g.plan).cost==0 and not g.works.active)
	# Outside work closes the museum, and bills still arrive.
	g.tiles[Vector2i(11,0)]={"id":1,"level":0,"uses":0,"broken":false,"turn":0,"kind":"Arcade","name":"A","fact":"x"}
	g.tiles[Vector2i(5,2)]={"id":1,"level":0,"uses":0,"broken":false,"turn":0,"kind":"Arcade","name":"B","fact":"x"}
	for i in 100: g.simulate(.1)
	assert(g.visits>0)
	g.events.book("school",g.day()+1)
	g.works.open()
	drag(g,"extend",Vector2(4.5,-2.5),Vector2(8.5,-.5))
	drag(g,"remove",Vector2(10.5,.5),Vector2(11.5,1.5))
	drag(g,"remove",Vector2(4.5,5.5),Vector2(8.5,6.5))
	assert(g.works.draft.has(g.DOOR) and not g.works.draft.has(Vector2i(8,6)))
	c=g.works.draft.changes(g.plan)
	assert(c.added==15 and c.days>=2)
	assert(g.works.stranded()[0]==[Vector2i(11,0)])
	g.works.refresh("A longer note, as shown after a drag that the builders cannot use at all.")
	for i in 3: await process_frame
	assert(g.works.panel.get_global_rect().end.y<=768 and g.works.panel.get_global_rect().end.x<=1366 and not g.dock.visible)
	var before=g.funds
	var visits=g.visits
	g.works.commit()
	assert(g.funds==before-c.cost and g.guests.is_empty() and g.events.booking.is_empty())
	assert(not g.plan.has(Vector2i(5,-1)))
	g.save_game()
	g.load_game()
	assert(g.works.job.size() and g.works.status()!="")
	g.relocate(1)
	assert(g.site==0)
	var closings=0
	for i in int(c.days*600)+20:
		var day=g.day()
		g.simulate(.1)
		if g.day()!=day:
			closings+=1
			assert(g.folder.records[-1].rent>0)
			await fits_screen(g)
			g.popup.hide()
		if g.works.job.size(): assert(g.visits==visits)
	assert(closings>=c.days and g.works.job.is_empty() and g.plan.has(Vector2i(5,-1)))
	assert(g.storage.size()==1 and not g.tiles.has(Vector2i(11,0)))
	for i in 200: g.simulate(.1)
	g.popup.hide()
	assert(g.visits>visits)
	# A themed room raises appeal.
	var appeal=g.appeal()
	for x in 3: g.tiles[Vector2i(x,0)]={"id":0,"level":0,"uses":0,"broken":false,"turn":0,"kind":"Computers","name":"C","fact":"x"}
	assert(g.themed()==1 and g.appeal()>=appeal+3)
	# A full museum of any outline keeps every exhibit within reach.
	var saved=g.plan.save()
	g.save_game()
	g.load_game()
	assert(g.plan.save()==saved)
	for n in [3,8]:
		for i in 2:
			g.sites=[{},{}]
			g.tiles=g.sites[i]
			g.storage.clear()
			g.guests.clear()
			g.plan_seed=n
			g.plans=[null,null,null]
			g.enter_site(i)
			g.cheats.fill()
			assert(g.cheats.cut_off().is_empty() and g.tiles.keys().all(func(t): return g.stands(t,g.tiles[t])))
			for step in 500:
				g.simulate(.1)
				g.popup.hide()
				for guest in g.guests: assert(g.plan.has(guest.cell) and (guest.cell==guest.next or g.plan.passable(guest.cell,guest.next)))
	# The report fits the screen with every section in use.
	g.staff=[false,false]
	g.ticket=12
	g.debt_days=1
	g.funds=-300
	g.licence_until=g.day()
	g.licence_renew=false
	g.events.book("school",g.day())
	g.cheats.run("wreck")
	for i in 10:
		if g.bankrupt: break
		g.funds=-300 if i==9 else 500
		g.close_day()
		await fits_screen(g)
		g.elapsed+=60
	assert(g.sheet.advice().size()>=3)
	var star=g.sheet.star
	g.sheet.hire(1)
	assert(g.sheet.star==star)
	assert(g.staff[1])
	await fits_screen(g)
	print("PASS: outlines, rooms, works, closures, saves and daily report")
	quit()
