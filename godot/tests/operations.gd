extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var g=load("res://Museum.tscn").instantiate()
	root.add_child(g)
	g.save_path="user://operations-test.save"
	g.speed=0
	var cafe=Vector2i(2,2)
	g.choose(4,1,{})
	g.act(cafe)
	g.act(cafe)
	for n in 4: await process_frame
	assert(g.popup.get_global_rect().encloses(g.menu.get_global_rect()))
	assert(g.popup.get_global_rect().encloses(g.menu.get_child(-1).get_global_rect()))
	g.popup.hide()
	for i in 2:
		var t=Vector2i(4+i,1)
		var name=["Amstrad CPC 464","Amstrad CPC 6128"][i]
		g.choose(0,0,{"name":name,"kind":"Computers","fact":"test"})
		g.act(t)
		g.act(t)
		g.menu.get_child(-1).pressed.emit()
		assert(is_equal_approx(g.room.camera.size,2.3) and g.room.focus.x==g.room.world(t).x)
		await process_frame
		var corners=0
		var joined=g.room.models[t].get_node("Joined").mesh
		for surface in joined.get_surface_count(): corners+=joined.surface_get_array_len(surface)
		assert(corners>75*24)
	var power=g.bills()[1]
	g.choose(2,0,{})
	g.act(Vector2i(6,4))
	assert(g.bills()[1]>power)
	g.litter[0][Vector2i(3,3)]=true
	g.tiles[Vector2i(4,1)].broken=true
	g.staff=[true,true]
	g.maintain(8)
	assert(g.litter[0].is_empty() and not g.tiles[Vector2i(4,1)].broken)
	var initial_rent=g.bills()[0]
	for i in 1900:
		var cash=g.funds
		var old=g.day()
		g.simulate(.1)
		if g.day()!=old:
			assert(g.popup.visible and g.report.contains("Wages"))
			assert(g.funds<cash)
			g.popup.hide()
		var reserved={}
		for guest in g.guests:
			for cell in [guest.cell,guest.next]:
				assert(not g.tiles.has(cell))
				assert(not reserved.has(cell) or reserved[cell]==guest)
				reserved[cell]=guest
		if i%50==0: await process_frame
	assert(g.visits>10 and g.bills()[0]>initial_rent)
	g.save_game()
	g.staff=[false,false]
	g.confirm_load()
	g.menu.get_child(2).pressed.emit()
	assert(g.staff==[true,true])
	print("PASS: routing, bills, staffing, popup bounds, CPC zoom, saves")
	quit()
