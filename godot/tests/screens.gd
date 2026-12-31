extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var gallery=preload("res://Gallery.gd").new()
	root.add_child(gallery)
	var count=0
	var data=preload("res://Collection.gd").DATA
	for kind in data:
		for row in data[kind]:
			var title=row.split("|")[0]
			var obj={"name":title,"kind":kind,"level":0,"id":0 if kind=="Computers" else 1,"broken":false}
			gallery.preview(obj,Vector2i(4,3),1)
			assert(gallery.ghost.visible)
			if kind!="Computers": continue
			var glass=gallery.ghost.get_node("BootScreen")
			assert(glass.material_override.albedo_texture==gallery.BOOT[title])
			if title.begins_with("Amstrad CPC"):
				assert(glass.mesh.size.x<=.425 and glass.mesh.size.y<=.33)
				assert(is_equal_approx(glass.position.x,-.034))
			obj.broken=true
			gallery.preview(obj,Vector2i(4,3),1)
			assert(not gallery.ghost.has_node("BootScreen"))
			count+=1
	assert(count==20)
	print("PASS: all previews, 20 computer displays and power-off states")
	quit()
