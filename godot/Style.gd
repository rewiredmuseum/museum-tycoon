extends RefCounted
# Shared look of the interface: smoked-glass panels, brass trim and a serif title.
const BRASS=Color("c9a86a")
const TEXT=Color("ece7dc")
const SOFT=Color("a9a69d")
const PANEL=Color("191b1ff2")
static var serif=null

static func title_font():
	if serif==null:
		serif=FontVariation.new()
		serif.base_font=load("res://font/PlayfairDisplay-SemiBold.woff2").duplicate()
		serif.base_font.fallbacks=[ThemeDB.fallback_font]
		serif.opentype_features={TextServerManager.get_primary_interface().name_to_tag("lnum"):1}
	return serif

static func box(color,margin=0,radius=6,border=Color.TRANSPARENT,shadow=0):
	var style=StyleBoxFlat.new()
	style.bg_color=color
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	if border.a>0:
		style.border_color=border
		style.set_border_width_all(1)
	if shadow:
		style.shadow_color=Color(0,0,0,.45)
		style.shadow_size=shadow
		style.shadow_offset=Vector2(0,shadow/3.0)
	return style

static func panel(margin=24): return box(PANEL,margin,10,Color(BRASS,.42),22)

static func button(b,strong=false):
	# A moulded key: lighter along the top edge, darker below.
	for state in ["normal","hover","pressed","disabled","focus"]:
		var tone={"normal":Color("33363c"),"hover":Color("454950"),"pressed":Color("22242a"),"disabled":Color("24262a"),"focus":Color("454950")}[state]
		if strong and state!="disabled": tone={"normal":Color("8a6a34"),"hover":Color("a5813f"),"pressed":Color("6d5227"),"focus":Color("a5813f")}[state]
		var style=box(tone,0,6)
		style.content_margin_left=13
		style.content_margin_right=13
		style.content_margin_top=5
		style.content_margin_bottom=5
		style.border_color=tone.lightened(.17) if state!="pressed" else tone.darkened(.35)
		style.border_width_top=1
		if state!="disabled":
			style.shadow_color=Color(0,0,0,.4)
			style.shadow_size=2
			style.shadow_offset=Vector2(0,2)
		if state=="focus":
			style.border_color=BRASS
			style.set_border_width_all(1)
		b.add_theme_stylebox_override(state,style)
	b.add_theme_color_override("font_color",TEXT)
	b.add_theme_color_override("font_disabled_color",Color(TEXT,.34))

static func title(label,points=22):
	label.add_theme_font_override("font",title_font())
	label.add_theme_font_size_override("font_size",points)
	label.modulate=Color("e6c88f")
