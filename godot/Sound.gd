extends Node

const SETTINGS="user://audio.cfg"
const CUES=["click","closing","fault","fixed","hit","loss","miss","place","sale","win"]
var music=AudioStreamPlayer.new()
var voice=AudioStreamPlayer.new()
var effects={}
var levels={"Music":.48,"Effects":.55,"Speech":1.0}
var muted=false
static var station=""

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
	voice.stream=preload("res://audio/joshua.wav")
	voice.finished.connect(mix)
	for cue in CUES:
		var player=AudioStreamPlayer.new()
		player.stream=load("res://audio/"+cue+".wav")
		add_child(player)
		effects[cue]=player
	mix()
	music.play()
	music.stream_paused=not station.is_empty()

func mix():
	var master=0.0 if muted else 1.0
	music.volume_linear=master*levels.Music*(.22 if voice.playing and levels.Speech>0 else 1.0)
	voice.volume_linear=master*levels.Speech
	for cue in effects:
		effects[cue].volume_linear=master*levels.Effects*(.26 if cue=="click" else .74)

func cue(id):
	if not muted and levels.Effects>0: effects[id].play()

func greet():
	if muted or levels.Speech==0: return
	voice.play()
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
