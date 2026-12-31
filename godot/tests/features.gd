# Run with godot --headless --script tests/features.gd
extends SceneTree

func _initialize():
	run.call_deferred()

func fits_screen(g):
	for i in 4: await process_frame
	var box=g.popup.get_rect()
	assert(box.position.x>=0 and box.position.y>=0 and box.end.x<=1366 and box.end.y<=768)

func run():
	var g=load("res://Museum.tscn").instantiate()
	root.add_child(g)
	g.save_path="user://features-test.save"
	g.speed=0
	# Never open the real stream in this test.
	g.sound.radio.host="127.0.0.1"
	g.sound.radio.port=9
	g.sound.radio.tls=null
	# Radio needs a speaker and a licence.
	assert(g.radio_blocker().contains("speaker"))
	g.choose(5,0,{})
	g.act(Vector2i(2,1))
	assert(g.has_speaker() and g.funds==1440)
	g.act(Vector2i(2,1))
	assert(g.popup.visible and g.radio_info.text.contains("LTBR.FM"))
	assert(g.radio_blocker().contains("licence"))
	await fits_screen(g)
	g.licence_until=g.day()+1
	assert(g.radio_blocker()=="")
	g.sound.tune(true)
	await process_frame
	assert(g.sound.radio.on and g.sound.music.stream_paused and g.radio_button.visible)
	g.close_day()
	g.elapsed+=60
	g.licence_renew=true
	var before=g.funds
	g.close_day()
	assert(g.report.contains("renewed") and g.licence_until==g.day()+30 and g.funds<before-120)
	g.elapsed+=60
	g.licence_until=g.day()
	g.licence_renew=false
	g.close_day()
	assert(g.report.contains("expired"))
	g.elapsed+=60
	await process_frame
	await process_frame
	assert(not g.sound.radio.on and g.sound.radio.client==null and not g.sound.music.stream_paused)
	# Quotes ignore case and punctuation.
	assert(not g.cheats.enter("nothing"))
	assert(g.cheats.enter("HACK the planet!!") and g.funds>10000)
	g.choose(0,0,{"kind":"Computers","name":"Mine","fact":"x"})
	g.act(Vector2i(4,0))
	assert(g.cheats.enter("shall we play a game"))
	assert(g.tiles[Vector2i(4,0)].name=="Mine" and g.has_cafe() and g.has_speaker() and g.licensed())
	assert(g.staff==[true,true] and g.tiles.size()>=28)
	var size=g.tiles.size()
	g.cheats.fill()
	assert(g.tiles.size()==size)
	for t in g.tiles:
		if g.tiles[t].id<2: assert(g.route(g.DOOR,g.stops(t),g.blocked()).size()>1)
	assert(g.cheats.cut_off().is_empty())
	g.cheats.menu()
	await fits_screen(g)
	g.cheats.run("wreck")
	assert(g.tiles.values().any(func(o): return o.broken) and g.litter[g.site].size()>0)
	var poor=g.ratings.mean()
	g.cheats.run("fix")
	assert(g.ratings.mean()>poor and g.litter[g.site].is_empty())
	g.cheats.run("upgrade")
	assert(g.tiles.values().all(func(o): return o.level==2 or o.id in [2,3,5]))
	for row in g.cheats.LIST:
		g.sound.say(row[3])
		assert(g.sound.voice.playing and g.sound.voice.stream==g.sound.LINES[row[3]])
	# Every booking can be hosted in a full museum.
	for id in g.events.KINDS:
		g.popup.hide()
		if fmod(g.elapsed,60)>1: g.cheats.run("close")
		g.popup.hide()
		g.cheats.run(id)
		assert(g.events.live())
		var date=g.day()
		while g.day()==date: g.simulate(.1)
		print(g.report.replace("\n"," | "))
		assert(g.report.contains(g.events.KINDS[id].title) and g.events.booking.is_empty())
		assert(g.report.contains("%d of %d"%[g.events.KINDS[id].people,g.events.KINDS[id].people]))
		await fits_screen(g)
	assert(g.ratings.reviews>20 and g.ratings.reputation>=1 and g.ratings.reputation<=5)
	g.ratings.menu()
	await fits_screen(g)
	g.office()
	await fits_screen(g)
	g.trade()
	await fits_screen(g)
	g.audio_menu()
	await fits_screen(g)
	# Offer, accept, save and load.
	g.popup.hide()
	g.events.propose("school")
	g.update_hud()
	assert(g.event_card.visible and g.event_choice.visible)
	g.events.accept()
	assert(g.events.booking.day==g.day()+1 and not g.events.live())
	var saved=[g.licence_until,g.ratings.save().duplicate(true),g.events.save().duplicate(true)]
	g.save_game()
	g.licence_until=0
	g.ratings.reviews=0
	g.events.booking={}
	g.load_game()
	assert([g.licence_until,g.ratings.save(),g.events.save()]==saved)
	print("PASS: radio licence, cheats, ratings, bookings and saves")
	quit()
