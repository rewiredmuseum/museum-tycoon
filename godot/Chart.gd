extends Control
# Small bar or line chart drawn on paper. One axis, hover for values.
const INK=Color("2f2a24")
const SOFT=Color("74695a")
const GRID=Color("e2d6ba")
const PAPER=Color("f8f1df")
const INCOME=Color("1f77b4")
const COSTS=Color("d9622b")
var title=""
var labels=[]
var series=[]        # [{name, color, values}]
var line=false
var unit="£"
var highlight=-1     # One bar in a single series to stand out.
var ceiling=0.0      # Fixed top of the axis, when above 0.
var hovered=-1

func _init(): custom_minimum_size=Vector2(540,196)

func _ready():
	mouse_exited.connect(func():
		hovered=-1
		queue_redraw())

func show_value(value):
	if unit!="£": return ("%.1f"%value if value!=roundf(value) else str(int(value)))+unit
	return ("−£" if value<0 else "£")+str(absi(roundi(value)))

func plot(): return Rect2(58,34,size.x-74,size.y-62)

static func step_for(span):
	var raw=maxf(span,.001)/3.0
	var power=pow(10,floor(log(raw)/log(10)))
	for n in [1,2,5,10]:
		if n*power>=raw: return n*power
	return 10*power

func bounds():
	var low=0.0
	var high=ceiling
	for s in series:
		for v in s.values:
			low=minf(low,v)
			high=maxf(high,v)
	var step=step_for(high-low)
	if ceiling>0: return [0.0,ceiling,1.0]
	if unit!="£": step=maxf(1,step)
	return [floorf(low/step)*step,maxf(ceilf(high/step),1)*step,step]

func _gui_input(event):
	if event is InputEventMouseMotion and labels.size():
		var area=plot()
		var at=int((event.position.x-area.position.x)/area.size.x*labels.size())
		hovered=at if area.grow(12).has_point(event.position) and at>=0 and at<labels.size() else -1
		queue_redraw()

func write(at,text,color=SOFT,points=12,align=HORIZONTAL_ALIGNMENT_LEFT,width=-1):
	draw_string(get_theme_default_font(),at,text,align,width,points,color)

func _draw():
	var area=plot()
	write(Vector2(0,15),title,INK,15)
	if labels.is_empty():
		write(Vector2(0,size.y/2),"Fills in when the first day closes",SOFT,14,HORIZONTAL_ALIGNMENT_CENTER,size.x)
		return
	var font=get_theme_default_font()
	if series.size()>1:
		var x=size.x-16
		for i in range(series.size()-1,-1,-1):
			x-=font.get_string_size(series[i].name,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
			write(Vector2(x,15),series[i].name,INK)
			draw_rect(Rect2(x-16,5,10,10),series[i].color)
			x-=34
	var b=bounds()
	var y_of=func(v): return area.end.y-(v-b[0])/(b[1]-b[0])*area.size.y
	var tick=b[0]
	while tick<=b[1]+b[2]*.1:
		var y=y_of.call(tick)
		draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),SOFT if is_zero_approx(tick) else GRID,1)
		write(Vector2(0,y+4),show_value(tick) if unit=="£" else str(snappedf(tick,.1)).trim_suffix(".0"),SOFT,11,HORIZONTAL_ALIGNMENT_RIGHT,50)
		tick+=b[2]
	var slot=area.size.x/labels.size()
	if hovered>=0: draw_rect(Rect2(area.position.x+hovered*slot,area.position.y,slot,area.size.y),Color(INK,.06))
	var every=ceili(labels.size()/12.0)
	for i in labels.size():
		if i%every==0: write(Vector2(area.position.x+i*slot,area.end.y+16),str(labels[i]),SOFT,11,HORIZONTAL_ALIGNMENT_CENTER,slot)
	for n in series.size():
		var s=series[n]
		if line:
			var points=PackedVector2Array()
			for i in s.values.size(): points.append(Vector2(area.position.x+(i+.5)*slot,y_of.call(s.values[i])))
			if points.size()>1: draw_polyline(points,s.color,2,true)
			for i in points.size():
				if i==hovered or i==points.size()-1:
					draw_circle(points[i],6,PAPER)
					draw_circle(points[i],4,s.color)
		else:
			var thick=minf(24,(slot-6)/series.size()-2)
			for i in s.values.size():
				var x=area.position.x+(i+.5)*slot+(n-series.size()/2.0)*(thick+2)+1
				var top=y_of.call(maxf(0,s.values[i]))
				var tall=y_of.call(minf(0,s.values[i]))-top
				if tall<.5: continue
				var box=StyleBoxFlat.new()
				box.bg_color=s.color if highlight<0 or highlight==i else Color(s.color,.38)
				var round=int(minf(4,tall))
				box.corner_radius_top_left=round if s.values[i]>0 else 0
				box.corner_radius_top_right=box.corner_radius_top_left
				box.corner_radius_bottom_left=round if s.values[i]<0 else 0
				box.corner_radius_bottom_right=box.corner_radius_bottom_left
				draw_style_box(box,Rect2(x,top,thick,tall))
	# Label the latest value, or the highlighted one, when there is one series.
	if series.size()==1 and hovered<0:
		var i=highlight if highlight>=0 else labels.size()-1
		var x=clampf(area.position.x+(i+.5)*slot-40,0,size.x-80)
		write(Vector2(x,y_of.call(maxf(0,series[0].values[i]))-8),show_value(series[0].values[i]),INK,12,HORIZONTAL_ALIGNMENT_CENTER,80)
	if hovered>=0:
		var rows=series.map(func(s): return "%s   %s"%[s.name,show_value(s.values[hovered])])
		rows.push_front(("Day " if highlight<0 else "")+str(labels[hovered]))
		var width=0.0
		for row in rows: width=maxf(width,font.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x)
		var card=Rect2(area.position.x+(hovered+.5)*slot+12,area.position.y,width+20,rows.size()*17+12)
		if card.end.x>size.x: card.position.x-=card.size.x+24
		var style=StyleBoxFlat.new()
		style.bg_color=INK
		style.set_corner_radius_all(5)
		draw_style_box(style,card)
		for i in rows.size(): write(card.position+Vector2(10,20+i*17),rows[i],PAPER)
