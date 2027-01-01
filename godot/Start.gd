extends Node2D
# Loading screen, start menu, settings and credits.

const Plan=preload("res://Plan.gd")
const Style=preload("res://Style.gd")
const MUSEUM="res://Museum.tscn"
const SHORTEST=1.2   # Seconds the loading screen stays up, so it does not flash by.
const INK=Color("191b1f")
const GOLD=Color("e6c88f")
var save_path="user://estate.save"
var waited=0.0
var museum: PackedScene
var gallery
var sound
var bar=ProgressBar.new()
var cover=ColorRect.new()
var panel=PanelContainer.new()
var menu=VBoxContainer.new()
var scroll=ScrollContainer.new()
var back=null         # Where Escape and the Back button lead.

func _ready():
	cover.size=Vector2(1366,768)
	cover.color=INK
	add_child(cover)
	var title=words(cover,"RE:WIRED MUSEUM TYCOON",44,GOLD)
	title.add_theme_font_override("font",Style.title_font())
	centre(title,290)
	bar.position=Vector2(433,380)
	bar.size=Vector2(500,14)
	bar.show_percentage=false
	for part in [["background","33363c"],["fill","c9a86a"]]:
		var style=StyleBoxFlat.new()
		style.bg_color=Color(part[1])
		style.set_corner_radius_all(7)
		bar.add_theme_stylebox_override(part[0],style)
	cover.add_child(bar)
	var data=preload("res://Collection.gd").DATA
	var row=data[data.keys().pick_random()].pick_random().split("|")
	centre(words(cover,"%s, %s\n%s"%[row[0],row[1],row[2]],18,Style.SOFT),420)
	ResourceLoader.load_threaded_request(MUSEUM)

func words(parent,text,points=17,color=Color.WHITE):
	var label=Label.new()
	# Windows line endings would otherwise show as double line breaks.
	label.text=text.replace("\r","")
	label.add_theme_font_size_override("font_size",points)
	label.modulate=color
	parent.add_child(label)
	return label

func centre(label,y):
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.position=Vector2(0,y)
	label.size.x=1366

func _process(dt):
	if museum:
		gallery.angle+=dt*.06
		gallery.orbit()
		# Slide the view sideways so the room sits beside the menu.
		gallery.camera.position-=gallery.camera.basis.x*5
		return
	waited+=dt
	var progress=[]
	var state=ResourceLoader.load_threaded_get_status(MUSEUM,progress)
	bar.value=100*minf(progress[0] if progress.size() else 0.0,waited/SHORTEST)
	if state in [ResourceLoader.THREAD_LOAD_FAILED,ResourceLoader.THREAD_LOAD_INVALID_RESOURCE]:
		centre(words(cover,"The museum could not be loaded. Please reinstall the game.",18,Color("ff957c")),500)
		set_process(false)
	elif state==ResourceLoader.THREAD_LOAD_LOADED and waited>=SHORTEST:
		museum=ResourceLoader.load_threaded_get(MUSEUM)
		open_menu()

func open_menu():
	cover.hide()
	gallery=load("res://Gallery.gd").new()
	add_child(gallery)
	gallery.camera.size=17
	gallery.sync(showcase(),[],Vector2i(-1,-1))
	sound=load("res://Sound.gd").new()
	add_child(sound)
	var style=StyleBoxFlat.new()
	style.bg_color=Color("191b1ff0")
	style.set_content_margin_all(44)
	panel.add_theme_stylebox_override("panel",style)
	panel.size=Vector2(560,768)
	add_child(panel)
	menu.add_theme_constant_override("separation",10)
	menu.alignment=BoxContainer.ALIGNMENT_CENTER
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	panel.add_child(scroll)
	menu.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	menu.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.add_child(menu)
	home()

func showcase():
	var tiles={}
	var data=preload("res://Collection.gd").DATA
	var n=0
	for spot in [[0,0],[2,0],[4,0],[7,0],[9,0],[11,0],[3,3],[5,3],[8,3],[1,6],[3,6],[9,6],[11,6]]:
		var kinds=["Computers","Consoles","Arcade","TV","Audio"]
		var kind=kinds[n%5]
		var row=data[kind][(n*3)%data[kind].size()].split("|")
		tiles[Vector2i(spot[0],spot[1])]={"id":0 if kind=="Computers" else 1,"level":0,"broken":false,"kind":kind,"name":row[0],"turn":2 if spot[1]==6 else 0}
		n+=1
	tiles[Vector2i(1,3)]={"id":1,"level":0,"broken":false,"kind":"Pinball","name":"Williams FunHouse","turn":1}
	return tiles

func button(title,action):
	var b=Button.new()
	b.text=title
	b.custom_minimum_size=Vector2(0,48)
	b.add_theme_font_size_override("font_size",18)
	Style.button(b,menu.get_child_count()<3)
	b.pressed.connect(func():
		sound.cue("click")
		action.call())
	menu.add_child(b)
	return b

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel") and museum and back!=null:
		sound.cue("click")
		back.call()

func page(title,parent=home):
	back=parent
	for child in menu.get_children():
		menu.remove_child(child)
		child.queue_free()
	Style.title(words(menu,title,34,GOLD),38)

func home():
	page("RE:WIRED\nMUSEUM TYCOON",null)
	words(menu,"Collect it. Repair it. Open the doors.",17,Style.SOFT)
	var saved=FileAccess.file_exists(save_path)
	var first=button("Continue",enter.bind("continue"))
	first.disabled=not saved
	var fresh=button("New museum",choose)
	button("How to play",guide)
	button("Sound",settings)
	button("Graphics",graphics)
	button("Credits",credits)
	button("Quit",func(): get_tree().quit())
	(first if saved else fresh).grab_focus()

var shape=0

func outline():
	# A new building outline, shown empty beside the menu.
	shape=randi_range(1,1<<30)
	gallery.build(Vector2i(12,7),0,[Vector2i(6,6)],Plan.make(Vector2i(12,7),[Vector2i(6,6)],shape))
	gallery.camera.size=17

func choose():
	page("New museum",leave)
	outline()
	var size_=words(menu,"",16)
	var describe=func(): size_.text="Every building has its own shape. This one has %d tiles.\nYou can rebuild it later, for a price."%gallery.plan.cells.size()
	describe.call()
	button("Show me another building",func():
		outline()
		describe.call()).grab_focus()
	if FileAccess.file_exists(save_path): words(menu,"Your saved museum is kept until you press Save in the new one.",15,Style.SOFT)
	button("Beginner   •   More time and lives in repairs and games",enter.bind("beginner"))
	button("Challenge   •   Shorter times, fewer lives",enter.bind("challenge"))
	button("Back",leave)

func leave():
	gallery.build(Vector2i(12,7))
	gallery.camera.size=17
	gallery.sync(showcase(),[],Vector2i(-1,-1))
	home()

func graphics():
	page("Graphics")
	words(menu,"Detailed looks best and suits a dedicated graphics card.\nChoose a lower setting if the game feels slow." if gallery.detailed() else "This computer is using the basic renderer,\nso some lighting effects are off.",16)
	for i in gallery.LEVELS.size():
		Style.button(button(gallery.LEVELS[i],func():
			gallery.set_quality(i)
			graphics()),gallery.quality==i)
	button("Back",home).grab_focus()

func enter(how):
	if how=="continue" or how=="challenge": get_tree().root.set_meta(how,true)
	if how!="continue" and shape: get_tree().root.set_meta("shape",shape)
	get_tree().change_scene_to_packed(museum)

func guide():
	page("How to play")
	words(menu,"""1.  Open Build catalogue and place exhibits on the floor.
2.  Visitors pay to come in and to use working exhibits.
3.  Click broken machines to repair them, and litter to clear it.
4.  Click any working exhibit to read about it and play its game.
5.  Hire staff, set prices and read the charts in the Office.
6.  Accept bookings from schools, coaches and the press.
7.  Use Building works to add rooms, walls and floor space.
8.  Move to larger premises when you need more.

Three closings in a row below £0 end the game.

Q and E   turn the view          W A S D   move
Wheel   zoom          R   rotate an item
Home   reset the view          M   mute""",16)
	button("Back",home).grab_focus()

func settings():
	page("Sound")
	for channel in sound.levels:
		var label=words(menu,"%s   %d%%"%[channel,roundi(sound.levels[channel]*100)],16)
		var slider=HSlider.new()
		slider.custom_minimum_size.y=26
		slider.value=roundi(sound.levels[channel]*100)
		menu.add_child(slider)
		slider.value_changed.connect(func(value):
			sound.levels[channel]=value/100.0
			label.text="%s   %d%%"%[channel,value]
			sound.mix()
			sound.save_settings())
	button("Unmute all" if sound.muted else "Mute all",func():
		sound.toggle()
		settings())
	button("Back",home).grab_focus()

func credits():
	page("Credits")
	words(menu,"""A Re:Wired Museum game

Live radio
LTBR.FM, London Tower Block Radio
Played live. The game is not made or endorsed by LTBR.FM.

Music, sound effects and artwork
Original work made for this game
Cheat voices generated with Flite
Mini-games are our own designs
Title lettering is Playfair Display, under the Open Font License

Made with Godot Engine

All third-party names and trademarks belong to their owners.
Historical references imply no affiliation or endorsement.""",15)
	button("Visit www.ltbr.fm",func(): OS.shell_open("https://www.ltbr.fm")).grab_focus()
	button("Software licences",licences)
	button("Back",home)

func licences():
	page("Software licences",credits)
	var text=TextEdit.new()
	text.editable=false
	text.focus_mode=Control.FOCUS_CLICK
	text.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
	text.custom_minimum_size=Vector2(470,480)
	text.text="Godot Engine\n\n"+Engine.get_license_text()+"\n\nComponents used by Godot Engine\n"
	for part in Engine.get_copyright_info():
		text.text+="\n%s\n"%part.name
		for piece in part.parts: text.text+="  © %s\n  Licence: %s\n"%["\n  © ".join(piece.copyright),piece.license]
	var full=Engine.get_license_info()
	for name_ in full: text.text+="\n\n%s\n\n%s"%[name_,full[name_]]
	menu.add_child(text)
	button("Back",credits).grab_focus()
