# Run with godot --headless --script tests/start.gd
extends SceneTree

func _initialize():
	run.call_deferred()

func press(s,text):
	for b in s.menu.get_children():
		if b is Button and b.text.begins_with(text):
			b.pressed.emit()
			return
	assert(false,"No button "+text)

func run():
	var save="user://estate.save"
	assert(not FileAccess.file_exists(save),"Run this with an empty user folder")
	change_scene_to_file("res://Start.tscn")
	await create_timer(.3).timeout
	var s=current_scene
	assert(s.cover.visible and s.museum==null)
	while s.museum==null: await process_frame
	await process_frame
	assert(not s.cover.visible and s.menu.get_child(2).disabled)
	for name in ["How to play","Sound","Credits"]:
		press(s,name)
		for i in 3: await process_frame
		assert(s.menu.get_combined_minimum_size().y<=680 and s.panel.size.x<=700)
		assert(s.menu.get_child(-1).get_global_rect().end.y<=768)
		var esc=InputEventAction.new()
		esc.action="ui_cancel"
		esc.pressed=true
		s._unhandled_input(esc)
		assert(s.back==null)
	assert(s.words(s,"one\r\ntwo").text=="one\ntwo")
	press(s,"Credits")
	press(s,"Software")
	assert(s.menu.get_child(1).text.contains("Permission is hereby granted"))
	press(s,"Back")
	press(s,"Back")
	press(s,"New museum")
	press(s,"Challenge")
	for i in 5: await process_frame
	var g=current_scene
	assert(g.name=="Museum" and not g.beginner)
	g.funds=4321
	g.pause_menu()
	press(g,"Save and return")
	for i in 5: await process_frame
	s=current_scene
	while s.museum==null: await process_frame
	await process_frame
	press(s,"Continue")
	for i in 5: await process_frame
	assert(current_scene.funds==4321)
	DirAccess.remove_absolute(save)
	print("PASS: loading, start menu, credits, new game and continue")
	quit()
