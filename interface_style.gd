extends Control

const NAMES=["Cổ điển","Noel","Năm mới","Mùa đông","Mùa hạ","Mùa xuân","Mùa thu","TNT"]
const SETS=[
	["0b1017","172331","47efd0","77b8d0","eaf3fb","98afc3","Segoe UI",5],
	["101c18","21362d","ff6f77","f2ca83","fff5e7","c4d4bc","Times New Roman",9],
	["161126","302348","ffd57c","ce92fd","fff3dc","d4c3e6","Arial",11],
	["102029","203a4d","a4e4ff","729cff","f1fbff","aecbdc","Segoe UI",6],
	["16251f","304131","ffd069","53ddb4","fff4cc","c1d5b8","Verdana",15],
	["24192a","3b2c41","ffacd7","aaddab","fff4fc","dec4d8","Calibri",13],
	["251914","423022","f4a765","ebcf80","fff3e3","d9bea5","Cambria",7],
	["201913","372e24","ffc04f","ff7851","fbf0db","d9c6a9","Consolas",2],
]
const LEGACY=[0,2,1,3,5,6]
var index=0
var age=0.
var header=false
var transitioning=false
var bg: Color
var card: Color
var accent: Color
var detail: Color
var ink: Color
var muted: Color
var radius: int
var font: SystemFont

static func legacy_color(index_value: int):
	return LEGACY[clampi(index_value,0,LEGACY.size()-1)]

func configure(value: int):
	index=clampi(value,0,NAMES.size()-1)
	var data=SETS[index]
	bg=Color(data[0])
	card=Color(data[1])
	accent=Color(data[2])
	detail=Color(data[3])
	ink=Color(data[4])
	muted=Color(data[5])
	radius=data[7]
	font=SystemFont.new()
	font.font_names=PackedStringArray([data[6],"Segoe UI","Noto Sans","Arial"])
	for letter in "ăâđêôơưĂÂĐÊÔƠƯấầẩẫậắằẳẵặếềểễệốồổỗộớờởỡợứừửữựýỳỷỹỵ":
		if font.has_char(letter.unicode_at(0)):continue
		font.font_names=PackedStringArray(["Segoe UI","Noto Sans","Arial"])
		break
	var vietnamese=SystemFont.new()
	vietnamese.font_names=PackedStringArray(["Segoe UI","Noto Sans","Arial"])
	var fallback_fonts: Array[Font]=[vietnamese,ThemeDB.fallback_font]
	font.fallbacks=fallback_fonts
	font.font_weight=700 if index in [2,7] else 400
	font.font_italic=index in [5,6]

func surface(tint: Color,edge: Color,rounded: int):
	var box=StyleBoxFlat.new()
	box.bg_color=tint
	box.set_corner_radius_all(rounded)
	box.border_color=edge
	box.set_border_width_all(1)
	box.content_margin_left=8
	box.content_margin_right=8
	return box

func create_theme():
	var theme=Theme.new()
	theme.default_font=font
	theme.default_font_size=16
	for type in ["Button","OptionButton","CheckButton","LineEdit","PopupMenu","Label","SpinBox"]:
		theme.set_color("font_color",type,ink)
		theme.set_color("font_hover_color",type,ink)
		theme.set_color("font_pressed_color",type,ink)
	for type in ["Button","OptionButton","LineEdit"]:
		for state in ["normal","hover","pressed","focus"]:
			theme.set_stylebox(state,type,surface(card if state=="normal" else card.lightened(.12),detail.darkened(.53),radius))
	theme.set_stylebox("panel","PopupMenu",surface(bg.lightened(.035),detail.darkened(.47),radius))
	theme.set_stylebox("hover","PopupMenu",surface(card.lightened(.10),detail.darkened(.43),radius))
	return theme

func start_transition():
	transitioning=true
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(1280,720)
	z_index=20
	if index==0:queue_free()

func _process(dt):
	age+=dt
	if age>=.46:queue_free()
	else:queue_redraw()

func _draw():
	if header:
		draw_rect(Rect2(Vector2.ZERO,size),Color(detail,.36))
		var spacing=[0,40,25,72,16,47,33,22][index]
		for i in range(0,1280,spacing):
			if i>390 and i<850:continue
			var pigment=accent if i%(spacing*2)==0 else detail
			draw_rect(Rect2(i,0,spacing*.52,2),Color(pigment,.72))
		return
	if not transitioning:return
	var progress=clampf(age/.46,0.,1.)
	var strength=1.-smoothstep(.06,1.,progress)
	draw_rect(Rect2(Vector2.ZERO,size),Color(bg,.31*strength))
	if index==7:
		for i in 17:
			var x=float(i)*88.-160.+progress*140.
			draw_colored_polygon(PackedVector2Array([Vector2(x,0),Vector2(x+19,0),Vector2(x+111,720),Vector2(x+92,720)]),Color(accent,.20*strength))
		return
	if index==2:
		for center in [Vector2(168,183),Vector2(1019,135),Vector2(775,525)]:
			for i in 12:
				var ray=Vector2.from_angle(i*TAU/12.)
				var end=32.+progress*(49.+i%3*13.)
				draw_line(center+ray*(end-12.),center+ray*end,Color(accent if i%2==0 else detail,.62*strength),2.,true)
		return
	for i in 33:
		var point=Vector2(fposmod(i*89.+i*i*13.,1280.),fposmod(i*43.+i*i*11.,720.))
		var drift=[Vector2.ZERO,Vector2(20,94),Vector2(30,-92),Vector2(83,64),Vector2(77,-52),Vector2(-70,92),Vector2(98,75)][index]
		point+=drift*progress
		var pigment=Color(accent if i%2==0 else detail,strength*(.36+.17*(i%3)))
		var r=2.+i%4
		if index in [1,3]:
			for angle in 3:
				var arm=Vector2.from_angle(angle*PI/3.)*r
				draw_line(point-arm,point+arm,pigment,1.4,true)
		else:
			draw_set_transform(point,i*.81+progress,Vector2(1.7,.65))
			draw_circle(Vector2.ZERO,r,pigment,true,-1.,true)
			draw_set_transform(Vector2.ZERO)
