extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var g=load("res://Museum.tscn").instantiate()
	root.add_child(g)
	g.save_path="user://management-test.save"
	g.speed=0
	g.funds=10000
	var pin={"kind":"Pinball","name":"Test table","fact":"Test"}
	for x in [2,4]:
		g.choose(1,1,pin)
		g.act(Vector2i(x,2))
	g.choose(4,2,{})
	g.act(Vector2i(8,3))
	g.tiles[Vector2i(2,2)].broken=true
	g.tiles[Vector2i(4,2)].uses=4
	var layout=g.tiles.duplicate(true)
	var balance=g.funds
	for i in [1,2,0,1]:
		g.relocate(i)
		assert(g.site==i and g.tiles==layout)
		assert(g.displayed("Test table")==2 and g.has_cafe())
		assert(g.bills()[0]==[8,28,55][i])
	assert(g.funds==balance-4400)
	var cheap=g.interval()
	g.ticket=10
	assert(g.interval()>cheap)
	var expensive=g.interval()
	g.campaign=true
	assert(g.interval()<expensive)
	g.save_game()
	g.confirm_load()
	g.menu.get_child(2).pressed.emit()
	assert(g.campaign and g.ticket==10 and g.tiles==layout)
	g.close_day()
	assert(g.history.size()==1 and not g.campaign)
	g.office()
	for i in 4: await process_frame
	assert(g.popup.get_rect().end.y<=768 and g.popup.position.y>=0)
	g.trade()
	for i in 4: await process_frame
	assert(g.popup.get_rect().end.y<=768 and g.popup.position.y>=0)
	var old=FileAccess.open(g.save_path,FileAccess.WRITE)
	old.store_var([500,[layout,layout.duplicate(true)],12,40.0,0,1])
	old.close()
	g.confirm_load()
	g.menu.get_child(2).pressed.emit()
	assert(g.storage.size()==3 and g.tiles.size()==3)
	g.retrieve(g.storage.find_custom(func(o): return o.id==1))
	g.act(Vector2i(0,1))
	assert(g.storage.size()==2 and g.funds==500 and g.displayed("Test table")==3)
	g.select(5)
	g.act(Vector2i(0,2))
	assert(g.displayed("Test table")==2)
	print("PASS: transfers, counts, demand, finances and legacy collections")
	quit()
