extends RefCounted
# Bookings: offered during the day, accepted or declined, held the next day.

const KINDS={
	"coach":{"title":"Coach party","people":24,"party":4,"need":4,"likes":[],
		"about":"24 visitors. Double café spending, more litter."},
	"school":{"title":"School visit","people":20,"party":4,"need":2,"likes":["Computers"],
		"about":"20 visitors at half price. They favour computers.\n£40 grant if everyone gets in."},
	"retro":{"title":"Retro gaming night","people":18,"party":3,"need":3,"likes":["Arcade","Pinball","Consoles"],
		"about":"18 players. Arcade, pinball and consoles earn triple.\n£40 to host."},
	"press":{"title":"Press visit","people":2,"party":2,"need":1,"likes":[],
		"about":"2 journalists, free entry. Their review moves\nyour rating a long way, up or down."}}
var game
var offer=""
var booking={}
var rolled=0
var last=""
var timer=0.0

func _init(museum): game=museum

func kind_of(o): return o.get("kind","Computers" if o.id==0 else "Arcade")

func suitable(id):
	var likes=KINDS[id].likes
	return game.tiles.values().filter(func(o): return o.id<2 and not o.broken and (likes.is_empty() or kind_of(o) in likes)).size()>=KINDS[id].need

func roll():
	rolled=game.day()
	if game.day()<2 or not booking.is_empty() or randf()>.5: return
	var ids=KINDS.keys().filter(func(id): return id!=last and suitable(id))
	if ids.size(): propose(ids.pick_random())

func propose(id):
	offer=id
	last=id
	game.sound.cue("sale")

func accept():
	if offer=="": return
	book(offer,game.day()+1)
	offer=""

func book(id,date):
	booking={"id":id,"day":date,"left":KINDS[id].people,"admitted":0,"takings":0,"judged":false}
	timer=0
	if id=="retro" and date==game.day(): host()

func host():
	booking.hosted=true
	game.funds-=40
	booking.takings-=40

func live(): return not booking.is_empty() and booking.day==game.day()

func tick(dt):
	if fmod(game.elapsed,60)>12 and rolled!=game.day(): roll()
	if not live() or booking.left<=0: return
	if booking.id=="retro" and not booking.has("hosted"): host()
	timer-=dt
	if timer>0: return
	timer=.5
	var info=KINDS[booking.id]
	var party=mini(info.party,booking.left)
	var price={"school":ceili(game.ticket/2.0),"press":0}.get(booking.id,game.ticket)
	if game.admit({"event":booking.id,"party":party,"price":price,"likes":info.likes,"cafe":2 if booking.id=="coach" else 1}):
		booking.left-=party
		booking.admitted+=party
		timer=1.8

func income(guest,amount):
	if live() and guest.get("event","")==booking.id: booking.takings+=amount

func fee(guest,o):
	return 3 if guest.get("event","")=="retro" and kind_of(o) in KINDS.retro.likes else 1

func litter(guest):
	return {"coach":1.8,"school":1.3}.get(guest.get("event",""),1.0)

func departed(guest):
	if guest.get("event","")=="press" and live(): judge()

func judge():
	if booking.judged: return
	booking.judged=true
	var score=game.ratings.mean()
	booking.score=score
	game.ratings.shift(clampf((score-3)*.8,-1,1))
	game.ratings.add(score,"Press: "+("A museum worth travelling for." if score>=4 else "A promising collection." if score>=3 else "Needs work before we return."))

func settle():
	# Called at closing. Returns the lines for the daily report.
	offer=""
	if not live(): return ""
	var info=KINDS[booking.id]
	if booking.id=="press" and booking.admitted>0: judge()
	var text="\n%s   •   %d of %d admitted   •   £%d"%[info.title,booking.admitted,info.people,booking.takings]
	if booking.left>0:
		game.ratings.shift(-.3)
		text+="\nSome of the party never got in. Rating −0.3"
	elif booking.id=="school":
		game.earn(40)
		text+="   •   Grant £40"
	if booking.judged: text+="\nPress score %.1f out of 5"%booking.score
	booking={}
	return text

func status():
	if offer!="": return "NEW BOOKING\n%s tomorrow\n%s"%[KINDS[offer].title,KINDS[offer].about]
	if booking.is_empty(): return ""
	var info=KINDS[booking.id]
	if live(): return "TODAY\n%s\n%d of %d admitted   •   £%d"%[info.title,booking.admitted,info.people,booking.takings]
	return "BOOKED\n%s tomorrow"%info.title

func save(): return [offer,booking,rolled,last]

func restore(data):
	offer=data[0]
	booking=data[1]
	rolled=data[2]
	last=data[3]
	timer=0
