extends Node
# LTBR.FM live radio. Follows https://www.ltbr.fm/games/integration.md
# The stream is decoded in memory as it arrives. Nothing is written to disk.

const CREDIT="LTBR.FM"
const LINK="https://www.ltbr.fm"
const RATE=44100
const FRAME=1152
const CONTEXT=5      # Earlier MP3 frames each chunk needs to decode cleanly.
const CHUNK=8        # New frames decoded at a time, about 0.2 seconds.
const STALL=10.0
const MAX_LAG=14*RATE/FRAME
const DELAY_MS=8500.0
const BACKOFF=[1.0,2.0,4.0,8.0,16.0,30.0]

var host="stream.ltbr.fm"
var path="/live"
var port=443
var tls=TLSOptions.client()
var proxy=[]         # Optional [host, port], used by the live test.

var on=false
var muted=false
var bus=0
var pan=AudioEffectPanner.new()
var player=AudioStreamPlayer.new()
var playback: AudioStreamGeneratorPlayback
var capacity=0

var client: HTTPClient
var requested=false
var retry=0.0
var attempts=0
var idle=0.0
var healthy=0.0
var connections=0

var interval=0       # icy-metaint
var until_meta=0
var meta_left=-1
var meta=PackedByteArray()
var raw=PackedByteArray()
var received=0       # Audio bytes on this connection.
var parsed=0         # Audio bytes already split into frames.
var starts=[]        # Blocks waiting for a sample position.
var frames=[]
var context=[]
var split=0          # Frames found on this connection.
var pushed=0
var fresh=true

var blocks=0
var serial=-1
var anchor=-INF      # Station timeline at sample 0, in ms.
var clock_guess=NAN
var tracks=[]
var show={}
var titles=[]        # [sample, text], for blocks without a schedule.

func _ready():
	bus=AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus,"Museum radio")
	AudioServer.add_bus_effect(bus,pan)
	var generator=AudioStreamGenerator.new()
	generator.mix_rate=RATE
	generator.buffer_length=1.0
	player.stream=generator
	player.bus=AudioServer.get_bus_name(bus)
	add_child(player)

func start():
	on=true
	attempts=0
	retry=0

func stop():
	on=false
	silence()

func silence():
	# Off means disconnected: close the connection and drop everything buffered.
	disconnect_stream()
	player.stop()
	playback=null
	clear_audio()
	retry=0
	attempts=0

func disconnect_stream():
	if client: client.close()
	client=null
	requested=false

func clear_audio():
	raw.clear()
	frames.clear()
	context.clear()
	meta.clear()
	starts.clear()
	titles.clear()
	tracks.clear()
	show={}
	received=0
	parsed=0
	split=0
	pushed=0
	blocks=0
	serial=-1
	anchor=-INF
	clock_guess=NAN
	meta_left=-1

func fail():
	disconnect_stream()
	retry=BACKOFF[mini(attempts,BACKOFF.size()-1)]
	attempts+=1

func _process(dt):
	if not on or muted:
		if client or player.playing: silence()
		return
	if client: receive(dt)
	else:
		retry-=dt
		if retry<=0: open()
	pump()

func open():
	client=HTTPClient.new()
	client.read_chunk_size=32768
	requested=false
	idle=0
	healthy=0
	fresh=true
	connections+=1
	if proxy.size()==2: client.set_https_proxy(proxy[0],proxy[1])
	if client.connect_to_host(host,port,tls)!=OK: fail()

func receive(dt):
	idle+=dt
	client.poll()
	var state=client.get_status()
	if state==HTTPClient.STATUS_CONNECTED and not requested:
		requested=true
		if client.request(HTTPClient.METHOD_GET,path,["Icy-MetaData: 1","Accept: audio/mpeg"])!=OK:
			fail()
			return
	elif state==HTTPClient.STATUS_BODY:
		if fresh:
			if client.get_response_code()!=200:
				fail()
				return
		for i in 8:
			var data=client.read_response_body_chunk()
			if data.is_empty(): break
			if fresh:
				# Anything left from a dropped connection gives way to live audio.
				restart_audio()
				fresh=false
			idle=0
			take(data)
			if client==null or client.get_status()!=HTTPClient.STATUS_BODY: break
		healthy+=dt
		if healthy>STALL: attempts=0
	elif state not in [HTTPClient.STATUS_RESOLVING,HTTPClient.STATUS_CONNECTING,HTTPClient.STATUS_REQUESTING]:
		fail()
		return
	if idle>STALL or frames.size()>MAX_LAG: fail()

func restart_audio():
	player.stop()
	playback=null
	clear_audio()
	interval=0
	var headers=client.get_response_headers_as_dictionary()
	for key in headers:
		if key.to_lower()=="icy-metaint": interval=int(headers[key])
	until_meta=interval

func take(data):
	# Remove the metadata blocks before the audio reaches the decoder.
	var at=0
	while at<data.size():
		if interval>0 and until_meta==0:
			if meta_left<0:
				meta_left=data[at]*16
				at+=1
			var n=mini(meta_left,data.size()-at)
			meta.append_array(data.slice(at,at+n))
			at+=n
			meta_left-=n
			if meta_left==0:
				if meta.size(): starts.append([received,read_block(meta)])
				meta.clear()
				meta_left=-1
				until_meta=interval
			continue
		var n=data.size()-at
		if interval>0: n=mini(n,until_meta)
		raw.append_array(data.slice(at,at+n))
		received+=n
		until_meta-=n
		at+=n
	split_frames()

static func frame_size(a,at):
	# MPEG-1 Layer III at 44.1 kHz. Returns 0 when this is not a frame header.
	if a[at]!=0xFF or (a[at+1]&0xFE)!=0xFA or (a[at+2]&0x0C)!=0: return 0
	var rate=[0,32,40,48,56,64,80,96,112,128,160,192,224,256,320,0][a[at+2]>>4]
	return int(144000*rate/RATE)+((a[at+2]>>1)&1) if rate else 0

func split_frames():
	var at=0
	while at+4<=raw.size():
		var n=frame_size(raw,at)
		if n==0:
			at+=1
			continue
		if at+n+4>raw.size(): break
		if frame_size(raw,at+n)==0:
			at+=1
			continue
		# A block belongs to the frame that holds the byte it came with.
		while starts.size() and starts[0][0]<parsed+at+n:
			place(starts.pop_front()[1],split*FRAME)
		frames.append(raw.slice(at,at+n))
		split+=1
		at+=n
	raw=raw.slice(at)
	parsed+=at

func pump():
	if playback==null:
		if frames.size()<2*RATE/FRAME: return
		player.play()
		playback=player.get_stream_playback()
		capacity=playback.get_frames_available()
	while frames.size()>CHUNK and playback.get_frames_available()>=CHUNK*FRAME:
		var pcm=decode(CHUNK)
		if pcm.is_empty(): return
		playback.push_buffer(pcm)
		pushed+=pcm.size()

func decode(count):
	# Decode earlier frames and one later frame too, then keep only the middle.
	var batch=context+frames.slice(0,count+1)
	var data=PackedByteArray()
	for frame in batch: data.append_array(frame)
	var skip=context.size()-missing(batch)
	context=(context+frames.slice(0,count)).slice(-CONTEXT)
	frames=frames.slice(count)
	var stream=AudioStreamMP3.load_from_buffer(data)
	var pcm=PackedVector2Array()
	if stream:
		var decoder=stream.instantiate_playback()
		decoder.start()
		# Cancel the mixer's resampling, so one output frame is one sample.
		var scale=AudioServer.get_mix_rate()/float(RATE)*1.000001
		var wanted=(maxi(skip,0)+count)*FRAME
		while pcm.size()<wanted:
			var part=decoder.mix_audio(scale,mini(FRAME,wanted-pcm.size()))
			if part.is_empty(): break
			pcm.append_array(part)
		pcm=pcm.slice(maxi(skip,0)*FRAME)
	# Always return the full length, so sample positions stay correct.
	pcm.resize(count*FRAME)
	return pcm

static func missing(batch):
	# The first frames may refer to bytes from before the batch. The decoder
	# outputs nothing for those.
	var have=0
	var count=0
	for frame in batch:
		var side=4 if frame[1]&1 else 6
		if (frame[side]<<1|frame[side+1]>>7)<=have: break
		have=mini(511,have+frame.size()-side-(17 if frame[3]>>6==3 else 32))
		count+=1
	return count

static func read_block(bytes):
	var text=bytes.get_string_from_utf8()
	var info={"title":field(text,"StreamTitle='")}
	var url=field(text,"StreamUrl='")
	if not url.contains("?"): return info
	var query={}
	for pair in url.get_slice("?",1).split("&"):
		query[pair.get_slice("=",0)]=pair.substr(pair.find("=")+1)
	if query.get("v")!="1": return info
	for key in ["s","p","t"]:
		if query.has(key): info[key]=query[key].to_int()
	info.k=query.get("k","")
	if query.has("d"):
		var code=query.d.uri_decode().replace("-","+").replace("_","/")
		while code.length()%4: code+="="
		var json=JSON.new()
		if json.parse(Marshalls.base64_to_raw(code).get_string_from_utf8())==OK and json.data is Dictionary:
			info.d=json.data
	return info

static func field(text,key):
	var from=text.find(key)
	if from<0: return ""
	from+=key.length()
	var end=text.find("';",from)
	return text.substr(from,end-from) if end>=0 else ""

func place(info,sample):
	blocks+=1
	titles.append([sample,info.title])
	if not info.has("p"): return
	if serial>=0 and info.get("s",serial)<serial-10:
		anchor=-INF
		tracks.clear()
	serial=info.get("s",serial)
	if info.has("t"): clock_guess=info.p-info.t-DELAY_MS
	# The first block is a repeat and is not in its place.
	if blocks>1: anchor=maxf(anchor,info.p-sample*1000.0/RATE)
	if not info.has("d"): return
	if info.d.get("dp") is Dictionary: show=info.d.dp
	var plan=[]
	if info.d.get("now") is Dictionary: plan.append(info.d.now)
	if info.d.get("q") is Array: plan.append_array(info.d.q)
	plan=plan.filter(func(x): return x is Dictionary and x.has("st"))
	if plan.is_empty(): return
	# The schedule can change, so newer entries replace older ones.
	tracks=tracks.filter(func(x): return x.st<plan[0].st).slice(-4)+plan

func played():
	return pushed-(capacity-playback.get_frames_available()) if playback else 0

func timeline():
	if anchor>-INF: return anchor+(played()/float(RATE)-AudioServer.get_output_latency())*1000
	return Time.get_unix_time_from_system()*1000+clock_guess

func hearing():
	# What the player hears now, or "" for a jingle or a gap.
	if playback==null: return ""
	if tracks.size() and (anchor>-INF or not is_nan(clock_guess)):
		var now=timeline()
		var found=null
		for track in tracks:
			if track.st<=now and (not track.has("du") or track.du==0 or now<track.st+track.du): found=track
		if found==null or found.get("k","track")!="track": return ""
		return " - ".join([found.get("a",""),found.get("ti","")].filter(func(x): return x!=""))
	var text=""
	for entry in titles:
		if entry[0]<=played(): text=entry[1]
	while titles.size()>8: titles.pop_front()
	return "" if text in ["London Tower Block Radio",CREDIT] else text

func state():
	if not on: return "Off"
	if muted: return "Muted, disconnected"
	if player.playing and playback.get_frames_available()<capacity: return "Live"
	return "Reconnecting" if attempts>0 else "Connecting"

func presenter():
	return " with ".join([show.get("n",""),show.get("dj","")].filter(func(x): return x is String and x!=""))

func _exit_tree():
	stop()
	AudioServer.remove_bus(AudioServer.get_bus_index("Museum radio"))
