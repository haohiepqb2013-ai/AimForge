extends Control

# Rear view with the wearer's right on screen right.
const CENTERS=[Vector2(35,14),Vector2(35,42),Vector2(56,45),Vector2(14,45),Vector2(44,87),Vector2(26,87)]
const PALETTE=[Color("96c6bd"),Color("ffc25c"),Color("ff605c"),Color("434e59")]
const INK=Color("112129")
var states=[]
var marks=[]
var tint=Color.WHITE
var health=-1.0

func refresh(body,accent):
	var next=[]
	for i in 6:
		var limit=body.arm_limit(i) if i in [2,3] else (34 if i>=4 else 48)
		var amount=body.damage[i]
		next.append(3 if body.severed&(1<<i) else (2 if amount>=limit else (1 if amount>0 else 0)))
	if health!=body.hp or next!=states or tint!=accent or marks!=body.impacts:
		health=body.hp
		states=next
		marks=body.impacts.duplicate()
		tint=accent
		queue_redraw()

func plate(x,y,w,h,color,cut=1.):
	var a=Vector2(x,y)
	draw_colored_polygon(PackedVector2Array([a+Vector2(cut,0),a+Vector2(w-cut,0),a+Vector2(w,cut),a+Vector2(w,h-cut),a+Vector2(w-cut,h),a+Vector2(cut,h),a+Vector2(0,h-cut),a+Vector2(0,cut)]),color)

func _draw():
	plate(0,0,70,120,Color("09131a92"),6)
	draw_rect(Rect2(1,117,68,4),INK)
	draw_rect(Rect2(1,117,68*clampf(health/100.,0.,1.),4),Color("ff474f"))
	var helmet=PALETTE[states[0]]
	plate(26,6,18,17,helmet.darkened(.32),4)
	plate(24,4,22,12,helmet,4)
	plate(23,12,24,4,helmet.darkened(.42))
	plate(31,6,8,6,helmet.darkened(.28))
	for side in [-1,1]:
		plate(33+side*10,13,4,7,helmet.darkened(.2))
		var arm=PALETTE[states[2 if side==1 else 3]]
		var x=35+side*20
		plate(x-6,25,12,19,arm,3)
		plate(x-5,26,10,8,arm.darkened(.32),2)
		plate(x-5,36,10,3,arm.lightened(.18))
		x+=side*2
		plate(x-5,43,10,17,arm.darkened(.16),2)
		plate(x-4,44,8,6,arm.darkened(.42))
		plate(x-5,59,10,9,arm.darkened(.35),3)
		var leg=PALETTE[states[4 if side==1 else 5]]
		x=35+side*8
		plate(x-7,61,14,22,leg,2)
		plate(x-6+side*2,68,12,10,leg.darkened(.29))
		plate(x-6+side*2,69,12,3,leg.darkened(.12))
		x+=side*2
		plate(x-6,82,12,20,leg,2)
		plate(x-5,81,10,10,leg.darkened(.42),2)
		plate(x-4,83,8,5,leg.darkened(.2))
		plate(x-6,99,12,12,leg.darkened(.37))
		plate(x-7+side*2,106,14,7,leg.darkened(.28),2)
		draw_line(Vector2(x-5,102),Vector2(x+5,102),leg,1.)
	var vest=PALETTE[states[1]]
	plate(20,24,30,38,vest,4)
	plate(23,27,24,29,vest.darkened(.3),3)
	plate(25,30,20,8,INK)
	draw_string(ThemeDB.fallback_font,Vector2(25,36),"SWAT",HORIZONTAL_ALIGNMENT_CENTER,20,6,Color.WHITE)
	for i in 3:
		plate(25,40+i*4,20,2,vest,.4)
		plate(20+i*10,53,9,10,vest.darkened(.45))
		plate(21+i*10,54,7,3,vest)
	for hit in marks:
		var zone=int(hit.x)
		if states[zone]==3:continue
		var at=CENTERS[zone]+Vector2(hit.y*[7,12,4,4,5,5][zone],(hit.z-.5)*[14,32,38,38,46,46][zone])
		draw_circle(at,3.3,INK,true,-1,true)
		draw_circle(at,2.5,Color.WHITE,true,-1,true)
		draw_circle(at,1.7,Color("ed243d"),true,-1,true)
	for i in states.size():
		if states[i]!=3:continue
		for dx in [-5,5]:
			var offset=Vector2(dx,5)
			draw_line(CENTERS[i]-offset,CENTERS[i]+offset,Color.WHITE,2.,true)
