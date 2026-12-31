extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var g=load("res://Museum.tscn").instantiate()
	root.add_child(g)
	g.save_path="user://finance-test.save"
	g.speed=0
	for step in 600:
		g.simulate(.1)
	assert(g.funds==1492 and g.visits==0 and g.report.contains("£0 takings"))
	g.funds=0
	g.close_day()
	assert(g.debt_days==1)
	g.funds=g.bills()[0]
	g.close_day()
	assert(g.funds==0 and g.debt_days==0)
	g.close_day()
	g.close_day()
	assert(g.debt_days==2 and not g.bankrupt)
	g.save_game()
	g.close_day()
	assert(g.bankrupt)
	var balance=g.funds
	g.simulate(60)
	assert(g.funds==balance)
	g.load_game()
	assert(not g.bankrupt and g.debt_days==2)
	g.office()
	for i in 4: await process_frame
	assert(g.popup.position.y>=0)
	print("PASS: empty day, zero recovery, game over and saved warning")
	quit()
