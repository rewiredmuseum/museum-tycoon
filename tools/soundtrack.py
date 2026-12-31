"""Original museum audio. Run with Python, NumPy, SciPy and FFmpeg with Flite."""
from pathlib import Path
import subprocess
import numpy as np
from scipy.io.wavfile import write
from scipy.signal import butter,sosfilt

out=Path(__file__).resolve().parents[1]/'godot/audio'
out.mkdir(exist_ok=True)
rate=32000
rng=np.random.default_rng(80)
beat=60/96
length=int(32*4*beat*rate)
mix=np.zeros((length,2))
def put(time,y,pan=0):
    start=round(time*rate)%length
    stereo=y[:,None]*np.sqrt([1-pan,1+pan])
    n=min(length-start,len(y))
    mix[start:start+n]+=stereo[:n]
    if n<len(y): mix[:len(y)-n]+=stereo[n:]

def tone(note,duration,kind='bell'):
    t=np.arange(round(duration*rate))/rate
    p=2*np.pi*440*2**((note-69)/12)*t
    env=np.minimum(1,t/.009)*np.clip((duration-t)/.055,0,1)
    if kind=='bass': return env*np.exp(-2*t)*(np.sin(p)+.25*np.sin(2*p)+.09*np.sin(3*p))
    if kind=='pad': return env*np.minimum(1,t/.28)*np.minimum(1,(duration-t)/.4)*(np.sin(p)+np.sin(p*1.004)+.28*np.sin(2*p))
    return env*np.exp(-3.4*t)*np.sin(p+1.4*np.exp(-9*t)*np.sin(2.001*p))

chords=[(38,[53,57,60,64]),(34,[53,57,62,65]),(41,[52,55,60,64]),(36,[52,55,58,62]),
        (31,[50,53,57,58]),(33,[52,55,60,64]),(34,[50,53,57,60]),(36,[53,55,60,62])]
for bar in range(32):
    section=bar//8
    root,notes=chords[bar%8]
    start=bar*4*beat
    for i,n in enumerate(notes):
        put(start+.024*i,.032*tone(n,2.65,'pad'),(-1)**i*.5)
        put(start+.035*i,.11*tone(n,1.3),i*.22-.35)
    for step,offset in [(0,0),(1.75,7),(2.5,12),(3.5,7)]:
        if section==2 and step: continue
        put(start+step*beat,.24*tone(root+offset,.64 if not step else .32,'bass'))
    pattern=[[0,2,1,3],[3,1,2,0,3],[1,3],[2,1,3,0,1]][section]
    for i,index in enumerate(pattern):
        if bar%4==3 and i>1: break
        when=start+beat*[.52,1.25,1.75,2.52,3.25][i]
        pitch=notes[(index+bar//2)%4]+12
        put(when,.112*tone(pitch,1.15),.27)
        put(when+.75*beat,.032*tone(pitch,1),-.57)
    if section==2 and bar%8<4: continue
    for i in range(8):
        time=start+(i*.5+.035*(i%2))*beat
        t=np.arange(8000)/rate
        hiss=rng.normal(size=len(t))
        if i in (0,4): put(time,.28*np.sin(2*np.pi*(50*t+2*(1-np.exp(-42*t))))*np.exp(-20*t))
        if i in (2,6): put(time,.066*hiss*np.exp(-29*t),-.1)
        if section!=0 or i%2: put(time,.023*np.diff(hiss,prepend=0)*np.exp(-75*t),.36)
write('/tmp/museum_music.wav',rate,(np.tanh(mix)*29000).astype('int16'))
def ff(*args):
    subprocess.run(['ffmpeg','-loglevel','error','-y',*args],check=True)
ff('-i','/tmp/museum_music.wav','-c:a','libvorbis','-q:a','4',str(out/'after_hours.ogg'))
for name,notes,step in [
    ('click',[79],.04),('place',[48,60,67],.065),('sale',[79,84,91],.07),
    ('fault',[51,45],.16),('fixed',[67,74,79],.1),('closing',[72,67,64,60],.17),
    ('win',[72,76,79,86,91],.085),('miss',[59,54],.07),('hit',[84,88],.045),
    ('loss',[57,53,50,45],.21)]:
    y=np.zeros(round((len(notes)+2)*step*rate))
    for i,n in enumerate(notes):
        a=round(i*step*rate)
        wave=tone(n,step*2.8)
        y[a:a+len(wave)]+=wave
    write(out/(name+'.wav'),rate,(y*13000).astype('int16'))
ff('-f','lavfi','-i',"flite=text='Greetings, Professor Falken.':voice=kal16",
   '-af','asetrate=14400,aresample=22050,highpass=f=240,lowpass=f=3300,acrusher=bits=9:mix=0.6,aecho=0.85:0.8:44:0.18,adelay=130,volume=2',
   str(out/'joshua.wav'))
