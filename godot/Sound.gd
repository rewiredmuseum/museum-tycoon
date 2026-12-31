extends Node

const SETTINGS="user://audio.cfg"
const CUES=["click","closing","fault","fixed","hit","loss","miss","place","sale","win"]
const LINES={
	"joshua":preload("res://audio/joshua.wav"),
	"fill":preload("res://audio/say_fill.wav"),
	"cash":preload("res://audio/say_cash.wav"),
	"fix":preload("res://audio/say_fix.wav"),
	"upgrade":preload("res://audio/say_upgrade.wav"),
	"coach":preload("res://audio/say_coach.wav"),
	"close":preload("res://audio/say_close.wav"),
	"wreck":preload("res://audio/say_wreck.wav")}
var music=AudioStreamPlayer.new()
var voice=AudioStreamPlayer.new()
var effects={}
var levels={"Music":.48,"Effects":.55,"Speech":1.0,"Radio":.6}
var muted=false
var radio=preload("res://Radio.gd").new()
var reach=1.0        # How well the nearest museum speaker is heard.

func _ready():
	var config=ConfigFile.new()
	if config.load(SETTINGS)==OK:
		for channel in levels:
			levels[channel]=clampf(config.get_value("audio",channel,levels[channel]),0,1)
		muted=config.get_value("audio","mute",false)
	add_child(music)
	music.stream=preload("res://audio/after_hours.ogg")
	music.stream.loop=true
	add_child(voice)
	voice.finished.connect(mix)
	for cue in CUES:
		var player=AudioStreamPlayer.new()
		player.stream=load("res://audio/"+cue+".wav")
		add_child(player)
		effects[cue]=player
	add_child(radio)
	mix()
	music.play()

func mix():
	var master=0.0 if muted else 1.0
	music.volume_linear=master*levels.Music*(.22 if voice.playing and levels.Speech>0 else 1.0)
	voice.volume_linear=master*levels.Speech
	radio.muted=muted
	radio.player.volume_linear=levels.Radio*reach*(.22 if voice.playing and levels.Speech>0 else 1.0)
	music.stream_paused=radio.on
	for cue in effects:
		effects[cue].volume_linear=master*levels.Effects*(.26 if cue=="click" else .74)

func cue(id):
	if not muted and levels.Effects>0: effects[id].play()

func say(id):
	# Computer-generated readings of the cheat quotes, see tools/voices.py.
	if muted or levels.Speech==0 or not LINES.has(id): return
	voice.stream=LINES[id]
	voice.play()
	mix()

func tune(on):
	if on: radio.start()
	else: radio.stop()
	mix()

func hear_from(loudness,side):
	reach=loudness
	radio.pan.pan=side
	mix()

func save_settings():
	var config=ConfigFile.new()
	for channel in levels: config.set_value("audio",channel,levels[channel])
	config.set_value("audio","mute",muted)
	config.save(SETTINGS)

func toggle():
	muted=not muted
	mix()
	save_settings()

func _exit_tree():
	for player in get_children(): player.stop()
