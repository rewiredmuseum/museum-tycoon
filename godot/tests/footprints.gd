# Run with godot --headless --script tests/footprints.gd
extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var game=load("res://Museum.tscn").instantiate()
	root.add_child(game)
	game.speed=0
	var t=Vector2i(4,3)
	var pin={"kind":"Pinball","name":"Test","fact":"Test"}
	game.choose(1,0,pin)
	game.room.preview(pin.merged({"id":1,"level":0,"broken":false}),t,0)
	assert(game.room.ghost.visible)
	for mesh in game.room.ghost.find_children("*","MeshInstance3D",true,false):
		assert(is_equal_approx(mesh.transparency,.38))
	game.act(Vector2i(6,5))
	game.act(Vector2i(1,6))
	assert(game.tiles.is_empty() and game.funds==1500)
	game.act(t)
	game.choose(2,0,{})
	game.act(t+Vector2i.DOWN)
	assert(game.tiles.size()==1 and game.funds==1350)
	game.act(t+Vector2i.RIGHT)
	game.rotate_tile(t)
	assert(game.tiles[t].turn==0)
	game.select(4)
	game.act(t+Vector2i.DOWN)
	game.turn=1
	game.act(t)
	assert(game.moving==t)
	var dest=Vector2i(1,2)
	game.act(dest)
	assert(game.anchor(dest+Vector2i.RIGHT)==dest)
	game.select(5)
	game.act(dest+Vector2i.RIGHT)
	assert(game.tiles.size()==1)
	var old={Vector2i(0,6):{"kind":"Pinball","id":1,"level":0,"turn":0}}
	assert(game.migrate(old)==0 and old[Vector2i(0,6)].turn==1)
	var crowd={}
	for x in 12:
		for y in 7:
			crowd[Vector2i(x,y)]={"id":2}
	crowd[t]=old[Vector2i(0,6)]
	assert(game.migrate(crowd)==150 and not crowd.has(t))
	game.choose(1,0,pin)
	game.room.preview(pin.merged({"id":1,"level":0,"broken":false}),t,0)
	assert(game.room.ghost.visible)
	for mesh in game.room.ghost.find_children("*","MeshInstance3D",true,false):
		assert(is_equal_approx(mesh.transparency,.38))
	game.act(t)
	var before=game.funds
	game.simulate(.1)
	assert(game.visits==game.guests[0].party)
	assert(game.funds==before+game.visits*2)
	for size in [1,2,3,4,1]:
		game.guests[0].party=size
		game.room.sync(game.tiles,game.guests,t)
		assert(game.room.people.size()==size)
		if size>1: assert(game.room.people[-1].scale.x<1)
	game.catalogue(3)
	for i in 4: await process_frame
	assert(game.popup.get_rect().end.x<=1366 and game.popup.get_rect().end.y<=768)
	print("Footprints, migration, groups and catalogue passed")
	quit()
