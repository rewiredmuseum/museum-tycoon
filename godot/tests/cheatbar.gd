# Run with godot --headless --script tests/cheatbar.gd
extends SceneTree

func _initialize():
	run.call_deferred()

func press(code,ch=0,ctrl=false,shift=false,alt=false):
	for down in [true,false]:
		var e=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.unicode=ch if down else 0
		e.ctrl_pressed=ctrl
		e.shift_pressed=shift
		e.alt_pressed=alt
		e.pressed=down
		Input.parse_input_event(e)
		for i in 2: await process_frame

func type(text):
	for c in text:
		await press(KEY_SPACE if c==" " else OS.find_keycode_from_string(c.to_upper()),c.unicode_at(0))

func run():
	var g=load("res://Museum.tscn").instantiate()
	root.add_child(g)
	g.speed=0
	await process_frame
	await press(KEY_C,0,true,true)
	assert(g.cheats.typing() and g.cheats.entry.text=="")
	# These letters include every camera, mute and rotate key.
	var view=[g.room.angle,g.room.focus,g.sound.muted]
	await type("wasdqemr")
	assert(g.cheats.entry.text=="wasdqemr" and view==[g.room.angle,g.room.focus,g.sound.muted])
	await press(KEY_ENTER)
	assert(g.cheats.typing() and g.cheats.entry.text=="" and g.cheats.reply.text.contains("No such"))
	await type("hack the planet")
	assert(g.cheats.entry.text=="hack the planet")
	await press(KEY_ENTER)
	assert(not g.cheats.typing() and g.funds==11500)
	await press(KEY_C,0,true,false,true)
	assert(g.cheats.typing())
	await press(KEY_UP)
	assert(g.cheats.entry.text=="hack the planet")
	await press(KEY_ESCAPE)
	assert(not g.cheats.typing())
	await press(KEY_QUOTELEFT,96)
	await type("help")
	await press(KEY_ENTER)
	assert(not g.cheats.typing() and g.popup.visible)
	for i in 4: await process_frame
	assert(g.popup.get_rect().end.y<=768 and g.popup.position.y>=0)
	await press(KEY_ESCAPE)
	assert(not g.popup.visible)
	# The camera works again once the bar has closed.
	await press(KEY_D,100)
	assert(g.room.focus!=view[1])
	print("PASS: cheat bar shortcuts, typing, recall and help")
	quit()
