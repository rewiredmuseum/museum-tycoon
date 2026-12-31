# Run with godot --headless --script tests/radio.gd
# Uses made-up silent audio and metadata. It does not contact LTBR.FM.
extends SceneTree

func _initialize():
	run.call_deferred()

func block(text):
	var bytes=text.to_utf8_buffer()
	while bytes.size()%16: bytes.append(0)
	return PackedByteArray([bytes.size()/16])+bytes

func entry(title,p,tracks):
	var plan={"dp":{"n":"Afternoon","dj":"Someone"},"now":tracks[0],"q":tracks.slice(1)}
	var code=Marshalls.raw_to_base64(JSON.stringify(plan).to_utf8_buffer()).replace("+","-").replace("/","_").replace("=","")
	return block("StreamTitle='%s';StreamUrl='https://www.ltbr.fm/now?v=1&s=%d&p=%d&t=1798040742629&k=track&i=8f&d=%s';"%[title,p/1000,p,code])

func run():
	var r=load("res://Radio.gd").new()
	root.add_child(r)
	r.set_process(false)
	var info=r.read_block("StreamTitle='The Band - Don't Stop';StreamUrl='https://www.ltbr.fm/now?v=2&p=5';".to_utf8_buffer())
	assert(info.title=="The Band - Don't Stop" and not info.has("p"))
	var frame=PackedByteArray([0xFF,0xFB,0x90,0x00])
	frame.resize(417)
	assert(r.frame_size(frame,0)==417)
	var audio=PackedByteArray()
	for i in 500: audio.append_array(frame)
	var a={"k":"track","a":"One","ti":"First","st":0,"du":103000}
	var b={"k":"track","a":"Two","ti":"Don't","st":103000,"du":60000}
	# The first block is a repeat. The second is in its place at byte 32000.
	var stream=PackedByteArray()
	for i in 13:
		stream.append_array(audio.slice(i*16000,(i+1)*16000))
		stream.append_array(entry("One - First",100000,[a,b]) if i in [0,1] else PackedByteArray([0]))
	r.interval=16000
	r.until_meta=16000
	var at=0
	while at<stream.size():
		var n=randi_range(1,5000)
		r.take(stream.slice(at,at+n))
		at+=n
	assert(r.received==13*16000 and r.frames.size()==int(13*16000/417.0)-1 or r.frames.size()==int(13*16000/417.0))
	for f in r.frames: assert(f==frame)
	assert(r.blocks==2)
	# Byte 32000 is in frame 76, so the timeline is at 100000 ms there.
	assert(is_equal_approx(r.anchor,100000-76*1152/44.1))
	r.player.play()
	r.playback=r.player.get_stream_playback()
	r.capacity=r.playback.get_frames_available()
	r.pushed=76*1152
	assert(r.hearing()=="One - First")
	r.pushed+=int(3.5*44100)
	assert(r.hearing()=="Two - Don't")
	r.pushed+=61*44100
	assert(r.hearing()=="")
	assert(r.presenter()=="Afternoon with Someone")
	r.playback=null
	assert(r.decode(8).size()==8*1152 and r.context.size()==5)
	var waits=[]
	for i in 7:
		r.fail()
		waits.append(r.retry)
	assert(waits==[1.0,2.0,4.0,8.0,16.0,30.0,30.0])
	r.stop()
	assert(r.client==null and r.frames.is_empty() and r.state()=="Off")
	print("PASS: metadata removal, frame splitting, title timing and reconnect delays")
	quit()
