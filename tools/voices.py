"""Computer-generated voices for the cheat quotes. Needs FFmpeg with Flite.

These are synthetic readings with simple effects. No film audio is used, and
they are not meant to sound like the actors.
"""
from pathlib import Path
import subprocess

out=Path(__file__).resolve().parents[1]/'godot/audio'
ROOM='aecho=0.85:0.8:44:0.18'
LINES={
    'joshua':('Greetings, Professor Falken.','kal16','asetrate=14400,aresample=22050,highpass=f=240,lowpass=f=3300,acrusher=bits=9:mix=0.6,'+ROOM),
    'fill':('Shall we play a game?','kal16','asetrate=14400,aresample=22050,highpass=f=240,lowpass=f=3300,acrusher=bits=9:mix=0.6,'+ROOM),
    'cash':('Hack the planet!','slt','atempo=1.05,highpass=f=300,lowpass=f=3600,acrusher=bits=8:mix=0.4'),
    'fix':("It's a Unix system. I know this!",'slt','asetrate=17000,aresample=22050,'+ROOM),
    'upgrade':('There is no spoon.','rms','atempo=0.88,aecho=0.8:0.7:90|180:0.3|0.2'),
    'coach':('Greetings, programs!','awb','flanger=depth=3:speed=0.6,'+ROOM),
    'close':('Great Scott!','rms','asetrate=17600,aresample=22050,'+ROOM),
    'wreck':("I'm going to wreck it!",'awb','asetrate=13600,aresample=22050,lowpass=f=3800'),
}
for name,(text,voice,effects) in LINES.items():
    # A text file avoids quoting trouble with apostrophes.
    source=Path('/tmp/museum_line.txt')
    source.write_text(text)
    target=out/('joshua.wav' if name=='joshua' else 'say_'+name+'.wav')
    subprocess.run(['ffmpeg','-loglevel','error','-y','-f','lavfi','-i',f'flite=textfile={source}:voice={voice}',
        '-af',effects+',adelay=130,loudnorm=I=-17:TP=-2,aresample=22050','-ac','1','-map_metadata','-1',str(target)],check=True)
