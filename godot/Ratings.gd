extends RefCounted
# Visitor reviews and the star rating that feeds back into demand.

const NAMES=["Collection","Condition","Cleanliness","Comfort","Value"]
const PRAISE=["So much to see!","Everything actually works.","Spotless galleries.","Lovely place to stop and rest.","Great value for money."]
const GRUMBLE=["Not many different exhibits.","Too many machines out of order.","There was rubbish on the floor.","Nowhere to sit down or get a drink.","Too expensive for what it is."]
var game
var reputation=0.0
var reviews=0
var comments=[]

func _init(museum): game=museum

func scores():
	var models={}
	var working=0
	var faults=0
	var decor=0
	for o in game.tiles.values():
		if o.id<2:
			if o.broken: faults+=1
			else:
				working+=1
				models[game.item_name(o)]=true
		elif o.id in [2,3]: decor+=1
	var comfort=1+minf(2,decor*.35)+(1.5 if game.has_cafe() else 0.0)+(.5 if game.sound.radio.on else 0.0)
	return [
		clampf(1+models.size()/3.0,1,5),
		5.0*working/(working+faults) if working+faults else 1.0,
		clampf(5-game.litter[game.site].size()*.5,0,5),
		clampf(comfort,1,5),
		clampf(5-1.1*maxf(0,game.ticket-game.fair_price()),0,5)]

func mean():
	return scores().reduce(func(a,b): return a+b,0.0)/NAMES.size()

func demand():
	return 1.0 if reviews==0 else 1+(reputation-3)*.12

func review(seen=true):
	var parts=scores()
	var value=mean() if seen else 1.5
	var stars=clampi(roundi(value+randf_range(-.6,.6)),1,5)
	reviews+=1
	reputation+=(stars-reputation)*maxf(.06,1.0/reviews)
	var text="We could not get near the exhibits."
	if seen:
		var low=parts.find(parts.min())
		var ranked=range(NAMES.size()).filter(func(i): return parts[i]>=4)
		text=GRUMBLE[low] if stars<4 or ranked.is_empty() else PRAISE[ranked.pick_random()]
	add(stars,text)

func add(stars,text):
	comments.push_front("%s  %s"%[draw(stars),text])
	if comments.size()>5: comments.pop_back()

func shift(amount):
	reviews=maxi(reviews,1)
	reputation=clampf((reputation if reputation>0 else 3.0)+amount,1,5)

static func draw(value):
	var full=clampi(roundi(value),0,5)
	return "★".repeat(full)+"☆".repeat(5-full)

func summary():
	return "%s   %.1f"%[draw(reputation),reputation] if reviews else "☆☆☆☆☆   No reviews yet"

func menu():
	game.show_menu("Visitor rating   /   "+summary())
	var parts=scores()
	var grid=GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",30)
	game.menu.add_child(grid)
	for i in NAMES.size():
		for text in [NAMES[i],"%s   %.1f"%[draw(parts[i]),parts[i]]]:
			var label=Label.new()
			label.text=text
			grid.add_child(label)
	var info=Label.new()
	info.text="Scores above are for the museum right now. The rating moves as groups leave.\nEffect on visitor demand: %+d%%     •     %d reviews"%[roundi((demand()-1)*100),reviews]
	info.text+="\n\nRECENT COMMENTS\n"+("\n".join(comments) if comments.size() else "Comments appear when visitors leave.")
	game.menu.add_child(info)

func save(): return [reputation,reviews,comments]

func restore(data):
	reputation=data[0]
	reviews=data[1]
	comments=data[2]
