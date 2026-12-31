extends Control
# Shared parts of every mini-game: start and end screens, lives, score and sound.
signal prize
signal ended(score)
const W=640.0
const H=420.0
const INK=Color("0b1420")
const WHITE=Color("f3f6fa")
const TEAL=Color("56e9da")
const GOLD=Color("ffcf80")
const RED=Color("ff6b57")
const BLUE=Color("6aa8ff")
const GREEN=Color("6fe08a")
const HANDLED=[KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_SPACE,KEY_ENTER,KEY_W,KEY_A,KEY_S,KEY_D,KEY_1,KEY_2,KEY_3,KEY_4]
var easy=true
var sound
var goal=10
var score=0
var lives=3
var playing=false
var over=false
var paid=false
var clock=0.0
var flash=0.0
var pilot=null       # Tests steer with these instead of the keyboard and mouse.
var pilot_aim=null
var speaker=AudioStreamPlayer.new()
static var tones={}

func _init():
	custom_minimum_size=Vector2(W,H)
	clip_contents=true

func _ready(): add_child(speaker)

# Each game fills these in.
func setup(): pass
func step(_dt): pass
func paint(): pass
func press(_key): pass
func click(_at): pass

func begin():
	score=0
	lives=5 if easy else 3
	over=false
	playing=true
	clock=0
	flash=0
	setup()

func pace(): return .78 if easy else 1.0

func add(points=1):
	score+=points
	if score>=goal and not paid:
		paid=true
		flash=2.5
		prize.emit()

func lose():
	lives-=1
	beep(140,.18)
	if lives<=0: finish()

func finish():
	if over: return
	over=true
	playing=false
	ended.emit(score)

func stick():
	if pilot!=null: return pilot
	var key=func(a,b): return int(Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b))
	return Vector2(key.call(KEY_RIGHT,KEY_D)-key.call(KEY_LEFT,KEY_A),key.call(KEY_DOWN,KEY_S)-key.call(KEY_UP,KEY_W))

func fire(): return pilot==null and Input.is_physical_key_pressed(KEY_SPACE)

func aim(): return pilot_aim if pilot_aim!=null else get_local_mouse_position().clamp(Vector2.ZERO,Vector2(W,H))

func beep(pitch,length=.06):
	if sound==null or sound.muted or sound.levels.Effects==0 or not speaker.is_inside_tree(): return
	var id="%d/%d"%[pitch,int(length*1000)]
	if not tones.has(id):
		var data=PackedByteArray()
		var count=int(22050*length)
		for i in count:
			var fade=minf(1,(count-i)/400.0)
			data.append(int((22 if fmod(i*pitch/22050.0,1)<.5 else -22)*fade)&255)
		var wave=AudioStreamWAV.new()
		wave.format=AudioStreamWAV.FORMAT_8_BITS
		wave.mix_rate=22050
		wave.data=data
		tones[id]=wave
	speaker.stream=tones[id]
	speaker.volume_linear=sound.levels.Effects
	speaker.play()

func _process(dt):
	if not is_visible_in_tree(): return
	advance(minf(dt,.05))
	queue_redraw()

func advance(dt):
	flash=maxf(0,flash-dt)
	if playing:
		clock+=dt
		step(dt)

func _input(event):
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed: return
	if event.physical_keycode not in HANDLED: return
	get_viewport().set_input_as_handled()
	if event.echo: return
	if not playing:
		if event.physical_keycode in [KEY_SPACE,KEY_ENTER]: begin()
		return
	press({KEY_W:KEY_UP,KEY_A:KEY_LEFT,KEY_S:KEY_DOWN,KEY_D:KEY_RIGHT}.get(event.physical_keycode,event.physical_keycode))

func _gui_input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		accept_event()
		if playing: click(event.position)
		else: begin()

func words(at,text,points=16,color=WHITE,middle=false):
	var font=get_theme_default_font()
	if middle: at.x-=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x/2
	draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,points,color)

func block(at,dims,color): draw_rect(Rect2(at-dims/2,dims),color)

func _draw():
	draw_rect(Rect2(0,0,W,H),INK)
	if playing or over: paint()
	if playing or over:
		words(Vector2(12,22),"Score %d / %d"%[score,goal],15,GOLD if paid else WHITE)
		words(Vector2(W-86,22),"Lives %d"%maxi(lives,0),15)
	if flash>0: words(Vector2(W/2,60),"Target reached! Keep going",20,GOLD,true)
	if not playing:
		draw_rect(Rect2(0,0,W,H),Color(INK,.72 if over else 0.0))
		words(Vector2(W/2,180),"Game over   •   %d"%score if over else "Ready?",34,GOLD,true)
		words(Vector2(W/2,226),"Space or click to play"+(" again" if over else ""),18,WHITE,true)
