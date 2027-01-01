extends RefCounted
# The end-of-day report: how the day went, why, and what to do about it.
const Chart=preload("res://Chart.gd")
const Style=preload("res://Style.gd")
const GOOD=Color("2c6e49")
const BAD=Color("a5301c")
var game
var star=null        # Most popular exhibit and its number of groups.
var extra=""         # Licence and booking lines for this closing.

func _init(museum): game=museum

func best():
	var used=game.tiles.values().filter(func(o): return o.get("today",0)>0)
	used.sort_custom(func(a,b): return a.today>b.today)
	return [used[0],used[0].today] if used.size() else null

func advice():
	# The most useful things to fix first. Each may carry a button.
	var list=[]
	var broken=game.tiles.values().filter(func(o): return o.broken).size()
	var litter=game.litter[game.site].size()
	var fair=game.fair_price()
	if game.debt_days>0:
		list.append([game.debt_warning()+(" Another negative close ends the game." if game.debt_days==game.DEBT_LIMIT-1 else ""),""])
	if not game.tiles.values().any(func(o): return o.id<2 and not o.broken):
		list.append(["Visitors stay away until a working exhibit is on display.",""])
	if broken: list.append(["%d machine%s out of order."%[broken," is" if broken==1 else "s are"],"" if game.staff[1] else "Hire technician   £18 a day",hire.bind(1)])
	if litter>2: list.append(["%d pieces of litter on the floor."%litter,"" if game.staff[0] else "Hire cleaner   £10 a day",hire.bind(0)])
	if game.ticket>fair+1: list.append(["Visitors think £%d is a fair ticket. You charge £%d."%[roundi(fair),game.ticket],"Set ticket to £%d"%roundi(fair),price.bind(roundi(fair))])
	elif game.ticket+1<=fair: list.append(["Visitors would happily pay £%d. You charge £%d."%[floori(fair),game.ticket],"Set ticket to £%d"%floori(fair),price.bind(floori(fair))])
	if not game.has_cafe() and game.tiles.size()>2: list.append(["A café would earn money from every visitor and raise comfort scores.",""])
	if not game.campaign and game.funds>60 and game.works.job.is_empty(): list.append(["Advertising brings 45% more demand for a day.","Advertise tomorrow   £18",advertise])
	return list.slice(0,3)

func hire(i):
	game.staff[i]=true
	show()

func price(n):
	game.ticket=clampi(n,1,12)
	show()

func advertise():
	game.campaign=true
	show()

func change(now,before,money=false):
	if before==null: return "First day"
	var gap=now-before
	if absf(gap)<.05: return "Same as yesterday"
	var size=game.folder.money(absf(gap)) if money else ("%.1f"%absf(gap) if gap!=roundf(gap) else str(absi(int(gap))))
	return ("▲ " if gap>0 else "▼ ")+size+" on yesterday"

func show():
	var books=game.folder
	var r=books.records[-1]
	var y=books.records[-2] if books.records.size()>1 else null
	var result=books.income(r)-books.costs(r)
	game.show_menu("Daily report")
	for child in game.menu.get_children(): child.hide()
	var sheet=books.paper(books.PAPER,20,4,4)
	sheet.shadow_color=Color(0,0,0,.5)
	sheet.shadow_size=26
	game.popup.add_theme_stylebox_override("panel",sheet)
	var page=VBoxContainer.new()
	page.custom_minimum_size.x=1000
	page.add_theme_constant_override("separation",8)
	game.menu.add_child(page)
	books.page=page
	var head=HBoxContainer.new()
	page.add_child(head)
	var title=books.text(head,"%s   •   Day %d"%[game.SITES[game.site],r.day],28)
	title.add_theme_font_override("font",Style.title_font())
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var verdict="Closed for building works" if r.get("shut",false) else "No visitors today" if r.visitors==0 else "A profitable day" if result>0 else "You broke even" if result==0 else "The day made a loss"
	books.text(head,verdict,19,GOOD if result>0 else BAD if result<0 else books.SOFT).size_flags_vertical=Control.SIZE_SHRINK_CENTER
	rule(page)
	books.tiles([
		["Result",books.money(result),change(result,books.income(y)-books.costs(y) if y else null,true)],
		["Visitors",str(r.visitors),change(r.visitors,y.visitors if y else null)],
		["Takings per visitor","£%.2f"%(books.income(r)/float(r.visitors)) if r.visitors else "–","Ticket £%d"%game.ticket],
		["Rating","%.1f"%r.rating if game.ratings.reviews else "–",change(snappedf(r.rating,.1),snappedf(y.rating,.1) if y else null) if game.ratings.reviews else "No reviews yet"],
		["Balance",books.money(r.balance),"After all bills"]])
	var columns=HBoxContainer.new()
	columns.add_theme_constant_override("separation",34)
	page.add_child(columns)
	var left=VBoxContainer.new()
	var right=VBoxContainer.new()
	for side in [left,right]:
		side.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		side.add_theme_constant_override("separation",3)
		columns.add_child(side)
	var most=maxf(1,[r.tickets,r.exhibits,r.cafe,r.other,r.rent,r.power,r.wages,r.ads,r.licence].max())
	heading(left,"Money in",books.income(r))
	for row in [["Tickets",r.tickets],["Exhibits",r.exhibits],["Café",r.cafe],["Prizes and grants",r.other]]: amount(left,row[0],row[1],most,Chart.INCOME)
	heading(left,"Money out",books.costs(r))
	for row in [["Rent",r.rent],["Power",r.power],["Wages",r.wages],["Advertising",r.ads],["Music licence",r.licence]]:
		if row[1]>0 or row[0] in ["Rent","Power","Wages"]: amount(left,row[0],row[1],most,Chart.COSTS)
	if r.spent!=0: books.text(left,"%s %s on exhibits and building today, not counted above"%["You also spent" if r.spent>0 else "Sales brought in",books.money(absf(r.spent))],13,books.SOFT)
	books.text(right,"Highlights",18)
	if star: books.text(right,"Most popular   •   %s, %d groups"%[game.item_name(star[0]),star[1]],15)
	if game.ratings.comments.size() and r.visitors>0: books.text(right,game.ratings.comments[0],15)
	for row in extra.strip_edges().split("\n",false): books.text(right,row,15)
	if star==null and r.visitors==0 and extra=="": books.text(right,"Nothing to report.",15,books.SOFT)
	var tips=advice()
	if tips.size(): books.text(right,"For tomorrow",18)
	for tip in tips:
		var row=HBoxContainer.new()
		row.add_theme_constant_override("separation",12)
		right.add_child(row)
		var label=books.text(row,tip[0],15)
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x=264
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if tip[1]!="":
			var b=game.button(row,tip[1],tip[2])
			b.custom_minimum_size=Vector2(204,32)
			b.add_theme_font_size_override("font_size",14)
			b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if game.campaign: books.text(right,"✓  Advertising booked for tomorrow",15,GOOD)
	if books.records.size()>1:
		var recent=books.records.slice(-10)
		books.chart(page,"Result each day",[{"name":"Result","color":Chart.INCOME,"values":recent.map(func(d): return books.income(d)-books.costs(d))}],recent.map(func(d): return d.day),{"custom_minimum_size":Vector2(1000,104)})
	var foot=HBoxContainer.new()
	foot.add_theme_constant_override("separation",10)
	foot.alignment=BoxContainer.ALIGNMENT_END
	page.add_child(foot)
	game.button(foot,"Open the office",func(): books.open("Overview"))
	Style.button(game.button(foot,"Start next day",game.popup.hide),true)

func rule(parent):
	var bar=ColorRect.new()
	bar.color=Color("2f2a24")
	bar.custom_minimum_size.y=2
	parent.add_child(bar)

func heading(parent,name,total):
	var row=HBoxContainer.new()
	parent.add_child(row)
	game.folder.text(row,name,18).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	game.folder.text(row,game.folder.money(total),18)

func amount(parent,name,value,most,color):
	# Name, a bar on one shared scale, and the figure.
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	parent.add_child(row)
	game.folder.text(row,name,15).custom_minimum_size.x=136
	var track=Control.new()
	track.custom_minimum_size=Vector2(230,20)
	track.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(track)
	var bar=Panel.new()
	var style=StyleBoxFlat.new()
	style.bg_color=color
	style.corner_radius_top_right=4
	style.corner_radius_bottom_right=4
	bar.add_theme_stylebox_override("panel",style)
	bar.position.y=4
	bar.size=Vector2(maxf(2,value/most*230) if value>0 else 0.0,12)
	track.add_child(bar)
	var figure=game.folder.text(row,game.folder.money(value),15)
	figure.custom_minimum_size.x=64
	figure.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
