# Run with godot --headless --script tests/expansion.gd
extends SceneTree

func _initialize():
	run.call_deferred()

func fits_screen(g):
	for i in 4: await process_frame
	var box=g.popup.get_rect()
	if not Rect2(0,0,1366,768).encloses(box): print("Too big: ",g.menu.get_child(0).text," ",box)
	assert(Rect2(0,0,1366,768).encloses(box))

func run():
	var data=load("res://Collection.gd").DATA
	var facts=load("res://Facts.gd").MORE
	var count=0
	for kind in data:
		for row in data[kind]:
			var parts=facts[row.split("|")[0]].split("|")
			assert(parts.size()==4 and Array(parts).all(func(x): return x.length()>3))
			count+=1
	assert(count==107 and facts.size()==107)
	var g=load("res://Museum.tscn").instantiate()
	root.add_child(g)
	g.save_path="user://expansion-test.save"
	g.speed=0
	g.funds=50000
	g.folder.opening=50000
	# Each building is a different size, with working doors and routes.
	var last=0
	for i in 3:
		if i: g.relocate(i)
		assert(g.area==g.SIZES[i] and g.room.area==g.area and g.DOOR.y==g.area.y-1 and g.doors.size()==i+1)
		var began=Time.get_ticks_msec()
		g.cheats.fill()
		g.room.sync(g.tiles,g.guests,Vector2i(-1,-1))
		print("%d x %d: %d items, filled in %d ms"%[g.area.x,g.area.y,g.tiles.size(),Time.get_ticks_msec()-began])
		assert(g.tiles.size()>last+10 and g.cheats.cut_off().is_empty())
		last=g.tiles.size()
		var names=g.tiles.values().filter(func(o): return o.id<2).map(func(o): return o.name)
		for name in names: assert(names.count(name)==1)
		var centre=g.room.camera.unproject_position(g.room.world(Vector2i(g.area.x-1,2)))
		assert(g.room.pick(centre,false)==Vector2i(g.area.x-1,2))
		for step in 700:
			g.simulate(.1)
			if g.popup.visible: g.popup.hide()
			if step%50==0: await process_frame
		assert(g.visits>0)
	# Moving somewhere smaller stores whatever does not fit.
	var total=g.tiles.size()
	g.relocate(0)
	assert(g.tiles.size()+g.storage.size()==total and g.storage.size()>0)
	for t in g.tiles: assert(Rect2i(Vector2i.ZERO,g.area).has_point(t) and t not in g.doors)
	g.relocate(1)
	g.save_game()
	var kept=[g.tiles.size(),g.storage.size(),g.folder.records.size()]
	g.relocate(2)
	g.load_game()
	assert(g.area==g.SIZES[1] and kept==[g.tiles.size(),g.storage.size(),g.folder.records.size()])
	# The books balance from one closing to the next.
	g.close_day()
	g.elapsed+=60
	var before=g.funds
	g.funds-=250
	g.cheats.run("cash")
	g.earn(75)
	g.close_day()
	var r=g.folder.records[-1]
	assert(r.spent==250 and r.balance==before+10000+g.folder.income(r)-g.folder.costs(r)-250)
	g.elapsed+=60
	for i in 40:
		g.earn(randi_range(0,300))
		g.close_day()
		g.elapsed+=60
	assert(g.folder.records.size()==30)
	g.bankrupt=false
	g.events.propose("school")
	for tab in g.folder.TABS:
		g.folder.open(tab)
		await fits_screen(g)
	g.show_menu("Plain")
	assert(g.popup.get_theme_stylebox("panel")==g.popup_style)
	# Every exhibit page fits, both from the catalogue and from the floor.
	for kind in data:
		for row in data[kind]:
			var p=row.split("|")
			var o={"id":0 if kind=="Computers" else 1,"level":0,"uses":0,"broken":false,"turn":0,"kind":kind,"name":p[0],"fact":p[1]+"\n"+p[2]}
			g.exhibit_page(o.id,0,o,0,0)
			await fits_screen(g)
			g.inspect_item(o,Vector2i(1,1))
			await fits_screen(g)
	g.premises()
	await fits_screen(g)
	g.pause_menu()
	await fits_screen(g)
	print("PASS: premises sizes, storage, exhibit pages, accounts and office tabs")
	quit()
