extends RefCounted
# The museum office: a manila folder with one tab per subject.
const Chart=preload("res://Chart.gd")
const TABS=["Overview","Staff","Prices","Marketing","Finances","Visitors"]
const INK=Color("2f2a24")
const SOFT=Color("74695a")
const MANILA=Color("dcbc7c")
const BACK=Color("b8965a")
const PAPER=Color("f8f1df")
const KEEP=30        # Days of figures kept for the charts.
var game
var tab="Overview"
var page: VBoxContainer
var records=[]
var opening=1500     # Balance after the last closing.

func _init(museum): game=museum

func paper(color,margin,top=8,bottom=8):
	var style=StyleBoxFlat.new()
	style.bg_color=color
	style.corner_radius_top_left=top
	style.corner_radius_top_right=top
	style.corner_radius_bottom_left=bottom
	style.corner_radius_bottom_right=bottom
	style.set_content_margin_all(margin)
	return style

func open(name=tab):
	tab=name
	game.show_menu("Museum office")
	for child in game.menu.get_children(): child.hide()
	var clear=StyleBoxEmpty.new()
	clear.set_content_margin_all(24)
	game.popup.add_theme_stylebox_override("panel",clear)
	var folder=VBoxContainer.new()
	folder.add_theme_constant_override("separation",0)
	game.menu.add_child(folder)
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",4)
	folder.add_child(row)
	for name_ in TABS:
		var b=game.button(row,name_,open.bind(name_))
		b.custom_minimum_size=Vector2(128,40)
		var here=name_==tab
		for state in ["normal","hover","pressed"]:
			b.add_theme_stylebox_override(state,paper(MANILA if here or state!="normal" else BACK,8,12,0))
		for ink in ["font_color","font_hover_color","font_pressed_color"]: b.add_theme_color_override(ink,INK)
	var gap=Control.new()
	gap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	game.button(row,"Close   ×",game.popup.hide)
	var cover=PanelContainer.new()
	cover.add_theme_stylebox_override("panel",paper(MANILA,16,0,12))
	folder.add_child(cover)
	var sheet=PanelContainer.new()
	sheet.add_theme_stylebox_override("panel",paper(PAPER,22,3,3))
	sheet.custom_minimum_size=Vector2(1010,520)
	cover.add_child(sheet)
	page=VBoxContainer.new()
	page.add_theme_constant_override("separation",12)
	sheet.add_child(page)
	call(tab.to_lower())

func text(parent,words,points=16,color=INK):
	var label=Label.new()
	label.text=words
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",color)
	parent.add_child(label)
	return label

func columns():
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",30)
	page.add_child(row)
	var both=[]
	for i in 2:
		var box=VBoxContainer.new()
		box.add_theme_constant_override("separation",10)
		row.add_child(box)
		both.append(box)
	return both

func tiles(entries):
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	page.add_child(row)
	for entry in entries:
		var card=PanelContainer.new()
		card.add_theme_stylebox_override("panel",paper(Color("efe3c6"),14))
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(card)
		var box=VBoxContainer.new()
		card.add_child(box)
		text(box,entry[0],13,SOFT)
		text(box,entry[1],25)
		text(box,entry[2],13,SOFT)

func chart(parent,title,series,labels,settings={}):
	var c=Chart.new()
	c.title=title
	c.series=series
	c.labels=labels
	for key in settings: c.set(key,settings[key])
	parent.add_child(c)
	return c

func recent(): return records.slice(-14)

func column(key): return recent().map(func(r): return r[key])

func days(): return column("day")

static func income(r): return r.tickets+r.exhibits+r.cafe+r.other

static func costs(r): return r.rent+r.power+r.wages+r.ads+r.licence

func money(value): return ("−£" if value<0 else "£")+str(absi(roundi(value)))

func overview():
	var bills=game.bills()
	tiles([
		["Balance",money(game.funds),"Day %d"%game.day()],
		["Takings today",money(game.revenue),"Bills so far "+money(bills[0]+bills[1]+bills[2]+(18 if game.campaign else 0))],
		["Visitors today",str(game.day_visits),"%d since opening"%game.visits],
		["Rating","%.1f"%game.ratings.reputation if game.ratings.reviews else "–",game.ratings.draw(game.ratings.reputation)]])
	if game.debt_days>0: text(page,"⚠  "+game.debt_warning(),16,Color("a5301c"))
	if not game.tiles.values().any(func(o): return o.id<2 and not o.broken):
		text(page,"⚠  Admissions are closed until a working exhibit is on display.",16,Color("a5301c"))
	text(page,"Last closed day",18)
	text(page,game.report,15)
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	page.add_child(row)
	game.button(row,"Museum radio",game.radio_menu)
	game.button(row,"Premises",game.premises)
	game.button(row,"Visitor rating",game.ratings.menu)
	game.button(row,"Sweep this floor   •   Litter: %d"%game.litter[game.site].size(),func():
		game.litter[game.site].clear()
		open())

func staff():
	text(page,"Staff",20)
	text(page,"Wages build up while someone is employed and are paid at closing.",14,SOFT)
	for i in 2:
		var card=PanelContainer.new()
		card.add_theme_stylebox_override("panel",paper(Color("efe3c6"),18))
		page.add_child(card)
		var row=HBoxContainer.new()
		card.add_child(row)
		var box=VBoxContainer.new()
		box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(box)
		var hired=game.staff[i]
		text(box,["Cleaner","Technician"][i]+("   •   Employed" if hired else "   •   Vacant"),19)
		text(box,["Picks up a piece of litter every few seconds.","Repairs a broken machine every few seconds."][i],15)
		var waiting=[game.litter[game.site].size(),game.tiles.values().filter(func(o): return o.broken).size()][i]
		text(box,"£%d a day   •   Wages owed today £%d   •   %d %s"%[[10,18][i],ceili(game.payroll[i]),waiting,["litter","faulty machines"][i]+" waiting"],14,SOFT)
		var b=game.button(row,"Dismiss" if hired else "Hire",func():
			game.staff[i]=not game.staff[i]
			open())
		b.custom_minimum_size=Vector2(130,46)
		b.size_flags_vertical=Control.SIZE_SHRINK_CENTER

func prices():
	text(page,"Admission",20)
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",16)
	page.add_child(row)
	game.button(row,"− £1",game.adjust_ticket.bind(-1)).disabled=game.ticket<=1
	text(row,"£%d per person"%game.ticket,25)
	game.button(row,"+ £1",game.adjust_ticket.bind(1)).disabled=game.ticket>=12
	text(page,"Visitors think about £%d is fair for this museum today. A better rating, more variety\nand larger premises let you charge more."%roundi(game.fair_price()),15)
	var estimate=range(1,13).map(func(p): return 60.0/game.interval(p)*2*p)
	chart(page,"Estimated ticket income a day at each price",[{"name":"Estimate","color":Chart.INCOME,"values":estimate}],range(1,13).map(func(p): return "£%d"%p),
		{"highlight":game.ticket-1,"custom_minimum_size":Vector2(940,230)})
	text(page,"An estimate from current demand. Queues, closed exhibits and group sizes change the real figure.",13,SOFT)

func marketing():
	text(page,"Marketing",20)
	tiles([
		["Appeal","%d / 100"%game.appeal(),"Variety, amenities, themed rooms, upkeep"],
		["Effect of rating","%+d%%"%roundi((game.ratings.demand()-1)*100),"on visitor demand"],
		["New group every","%.1f s"%game.interval(),"target, if there is room"]])
	var ad=game.button(page,"Run local advertising   •   £18 until closing   •   +45% demand",func():
		game.campaign=true
		open())
	ad.disabled=game.campaign or game.funds<18
	ad.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	if game.campaign: ad.text="Local advertising is running   •   £18 due at closing"
	text(page,"Bookings",18)
	var status=game.events.status()
	text(page,status if status!="" else "Nothing in the diary. Coach parties, schools, gaming nights and the press get in touch\nfrom day 2, once you have enough working exhibits.",15)
	if game.events.offer!="":
		var row=HBoxContainer.new()
		page.add_child(row)
		game.button(row,"Accept",func():
			game.events.accept()
			open())
		game.button(row,"Decline",func():
			game.events.offer=""
			open())

func finances():
	var both=columns()
	chart(both[0],"Income and running costs",[
		{"name":"Income","color":Chart.INCOME,"values":recent().map(income)},
		{"name":"Running costs","color":Chart.COSTS,"values":recent().map(costs)}],days(),{"custom_minimum_size":Vector2(540,235)})
	chart(both[0],"Balance at closing",[{"name":"Balance","color":Chart.INCOME,"values":column("balance")}],days(),{"line":true,"custom_minimum_size":Vector2(540,215)})
	text(both[1],"Accounts",20)
	if records.is_empty(): text(both[1],"No completed days yet.",15,SOFT)
	else: table(both[1])
	if game.debt_days>0: text(both[1],"⚠  Closed below £0 on %d of %d days"%[game.debt_days,game.DEBT_LIMIT],14,Color("a5301c"))
	text(both[1],"Other: prizes and grants. Purchases: exhibits, upgrades,\npremises and similar, less sales.",12,SOFT)

func table(parent):
	var shown=records.slice(-4)
	var grid=GridContainer.new()
	grid.columns=shown.size()+1
	grid.add_theme_constant_override("h_separation",16)
	grid.add_theme_constant_override("v_separation",5)
	parent.add_child(grid)
	var rows=[["",func(r): return "Day %d"%r.day],
		["Tickets",func(r): return money(r.tickets)],["Exhibits",func(r): return money(r.exhibits)],
		["Café",func(r): return money(r.cafe)],["Other",func(r): return money(r.other)],
		["Rent",func(r): return money(-r.rent)],["Power",func(r): return money(-r.power)],
		["Wages",func(r): return money(-r.wages)],["Advertising",func(r): return money(-r.ads)],
		["Licence",func(r): return money(-r.licence)],
		["Result",func(r): return money(income(r)-costs(r))],
		["Purchases",func(r): return money(-r.spent)],["Balance",func(r): return money(r.balance)]]
	for row in rows:
		var strong=row[0] in ["","Result","Balance"]
		text(grid,row[0],15 if strong else 14,INK if strong else SOFT)
		for r in shown:
			var cell=text(grid,row[1].call(r),15 if strong else 14)
			cell.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			cell.custom_minimum_size.x=58

func visitors():
	var both=columns()
	chart(both[0],"Visitors each day",[{"name":"Visitors","color":Chart.INCOME,"values":column("visitors")}],days(),{"unit":"","custom_minimum_size":Vector2(540,225)})
	chart(both[0],"Star rating at closing",[{"name":"Rating","color":Chart.INCOME,"values":column("rating")}],days(),{"unit":"","line":true,"ceiling":5.0,"custom_minimum_size":Vector2(540,215)})
	text(both[1],"Most used displays",20)
	var ranking=game.tiles.values().filter(func(o): return o.id<2 and o.get("plays",0)>0)
	ranking.sort_custom(func(a,b): return a.plays>b.plays)
	if ranking.is_empty(): text(both[1],"No visits yet.",15,SOFT)
	for o in ranking.slice(0,5):
		text(both[1],game.item_name(o),15)
		text(both[1],"%d group visits   •   £%d earned"%[o.plays,o.get("takings",0)],13,SOFT)
	text(both[1],"Latest comments",18)
	if game.ratings.comments.is_empty(): text(both[1],"None yet.",15,SOFT)
	for comment in game.ratings.comments.slice(0,3): text(both[1],comment,14)

func record(costs_,advertising,licence,total):
	records.append({"day":game.day(),"visitors":game.day_visits,
		"tickets":game.receipts[0],"exhibits":game.receipts[1],"cafe":game.receipts[2],
		"other":game.revenue-game.receipts[0]-game.receipts[1]-game.receipts[2],
		"rent":costs_[0],"power":costs_[1],"wages":costs_[2],"ads":advertising,"licence":licence,
		"spent":opening+game.revenue-total-game.funds,
		"shut":game.works.job.size()>0,"balance":game.funds,"rating":game.ratings.reputation})
	records=records.slice(-KEEP)
	opening=game.funds
