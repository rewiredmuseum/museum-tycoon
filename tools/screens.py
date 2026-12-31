"""Build original game textures for representative UK computer configurations.
Run with Pillow and DejaVu Sans Mono Bold installed. No ROM files needed.
"""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
art=Path(__file__).resolve().parents[1]/'godot/art/screens'
art.mkdir(exist_ok=True)
font=ImageFont.truetype('DejaVuSansMono-Bold.ttf',13)
def screen(name,bg,fg,lines='',x=18,y=16):
    global im,d,ink,key
    key=name
    ink=fg
    im=Image.new('RGB',(400,300),bg)
    d=ImageDraw.Draw(im)
    text(x,y,lines)
def text(x,y,s,c=None):
    assert all(x+font.getlength(line)<=400 for line in s.splitlines()),s
    d.multiline_text((x,y),s,font=font,fill=c or ink,spacing=1)
def rect(x,y,w,h,c=None):
    d.rectangle((x,y,x+w-1,y+h-1),fill=c or ink)
def save():
    im.save(art/(key+'.png'))
for n in ['zx80','zx81']:
    screen(n,'white','black')
    rect(30,258,10,16)
    text(31,258,'K','white')
    save()
screen('spectrum','#e9e9e9','black','© 1982 Sinclair Research Ltd',35,261)
save()
for n in ['+2','+3']:
    screen('plus'+n[-1],'#efefef','black')
    rect(92,68,216,146)
    rect(94,89,212,123,'#efefef')
    text(102,71,'128  '+n if n=='+2' else '128  +3','white')
    for i,c in enumerate(['red','gold','lime','cyan']):
        d.polygon([(240+12*i,87),(251+12*i,87),(265+12*i,69),(254+12*i,69)],fill=c)
    rect(95,91,210,18,'#50edf2')
    text(104,92,('Tape Loader' if n=='+2' else 'Loader')+'\n128 BASIC\n'+('Calculator\n48 BASIC\nTape Tester' if n=='+2' else 'Calculator\n48 BASIC'))
    text(98,256,'© 1986 Amstrad Plc' if n=='+2' else '© 1982, 1986, 1987 Amstrad Plc')
    save()
for name,msg in [('bbc','BBC Computer 32K\n\nBASIC\n\n>_'),('electron','Acorn Electron\n\nBASIC\n\n>_'),('arch','Arthur 1.20\n\n*_' )]:
    screen(name,'black','white',msg)
    save()
screen('c64','#9288ec','#a299ff')
rect(36,28,328,244,'#40318d')
text(41,39,'    **** COMMODORE 64 BASIC V2 ****\n\n 64K RAM SYSTEM  38911 BASIC BYTES FREE\n\nREADY.')
rect(41,110,8,14)
save()
screen('vic','#58ccdc','#382bab')
rect(40,24,320,252,'white')
for i,line in enumerate(['**** CBM BASIC V2 ****','',' 3583 BYTES FREE','','READY.']):
    d.text((55,37+i*17),line,font=ImageFont.truetype('DejaVuSansMono-Bold.ttf',21),fill=ink)
rect(55,129,13,17)
save()
for n in ['464','6128']:
    green=n=='464'
    screen('cpc'+n,'#04190e' if green else '#001c94','#88ff92' if green else '#ffff62')
    text(25,21,' Amstrad '+('64' if green else '128')+'K Microcomputer  (v'+('1' if green else '3')+')\n\n ©'+('1984' if green else '1985')+' Amstrad Consumer Electronics plc\n           and Locomotive Software Ltd.\n\n BASIC '+('1.0' if green else '1.1')+'\n\nReady')
    rect(25,135,9,14)
    save()
screen('dragon','#4bca56','#083c18','(C) 1982 DRAGON DATA LTD\n16K BASIC INTERPRETER\n(C) 1982 BY MICROSOFT\n\nOK')
rect(18,90,10,14)
save()
screen('oric','#faf7ed','black','ORIC EXTENDED BASIC V1.0\n© 1983 TANGERINE\n37631 BYTES FREE\n\nReady')
rect(18,90,9,14)
save()
screen('pcw','#071b11','#86ff82','CP/M Plus\n\nA>_')
save()
for name,bg,label in [('a500','#eeeeee','V1.3'),('a1200','#492775','3.0 ROM'),('mac','#cecece','?')]:
    screen(name,bg,'#191622')
    rect(147,92,106,110)
    rect(163,94,69,39,'#aaaeb8')
    rect(204,97,15,32)
    rect(157,146,86,52,'white')
    text(199-len(label)*4,160,label)
    if name=='a500':
        d.polygon([(85,212),(116,165),(176,165),(177,176),(146,181),(167,204),(145,221)],fill='white',outline='black')
    if name=='a1200':
        text(136,49,'AMIGA   3.0','white')
        text(138,232,'Insert disk','white')
    save()
screen('st','#36a259','black')
rect(0,0,400,19,'white')
text(6,1,' Desk   File   View   Options')
for i,label in enumerate(['FLOPPY DISK A','FLOPPY DISK B','TRASH']):
    rect(29,37+i*84,37,34)
    rect(34,43+i*84,27,6,'white')
    text(7,73+i*84,label)
save()
screen('pi','black','white','Raspbian GNU/Linux 7 raspberrypi tty1\n\nraspberrypi login: _')
save()
