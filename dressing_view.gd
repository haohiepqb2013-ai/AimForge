extends Node3D

const SUIT=Color("354d62")
const ARMOR=Color("253442")
const TRIM=Color("536a7c")
const GLOVE=Color("1b2834")
const GAUZE=Color("e0d9bc")
const CLAMP=Color("b7c4cd")

var game
var arm
var leg
var torso
var clamp_tool
var jaws=[]
var fragment
var hand
var wrap_roll
var wraps=[]
var wound

func piece(parent,at,size,tint,round_piece=false):
	var part=game.mesh(parent,at,size,tint,round_piece)
	var material=part.mesh.material
	material.roughness=.76
	material.emission_enabled=true
	material.emission=tint
	material.emission_energy_multiplier=.37
	part.layers=game.gear.VIEWMODEL_LAYER
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part

func pivot(parent):
	var node=Node3D.new()
	parent.add_child(node)
	return node

func glove(parent,at,side):
	var palm=pivot(parent)
	palm.position=at
	piece(palm,Vector3.ZERO,Vector3(.082,.057,.081),GLOVE,true)
	for i in 4:
		piece(palm,Vector3((i-1.5)*.018,.033,.013),Vector3(.024,.071,.027),TRIM,true)
	piece(palm,Vector3(side*.043,.012,.015),Vector3(.039,.059,.034),GLOVE,true)
	return palm

func setup(g):
	game=g
	g.cam.add_child(self)
	arm=pivot(self)
	piece(arm,Vector3(-.049,0.,0.),Vector3(.282,.106,.095),SUIT,true)
	piece(arm,Vector3(-.187,-.106,-.018),Vector3(.13,.285,.102),SUIT,true).rotation.z=-.49
	piece(arm,Vector3(-.103,.002,.044),Vector3(.094,.086,.023),ARMOR)
	for i in 3:
		piece(arm,Vector3(-.131+i*.027,.017,.057),Vector3(.009,.059,.008),TRIM)
	piece(arm,Vector3(.076,0.,0.),Vector3(.037,.097,.096),TRIM)
	var patient_glove=glove(arm,Vector3(.133,-.018,0.),-1.)
	patient_glove.rotation.z=-1.35

	leg=pivot(self)
	piece(leg,Vector3(-.092,-.042,-.01),Vector3(.35,.164,.151),SUIT,true)
	piece(leg,Vector3(.107,-.038,-.021),Vector3(.246,.125,.121),SUIT,true)
	piece(leg,Vector3(-.12,-.037,.056),Vector3(.092,.117,.034),ARMOR)
	for i in 3:
		piece(leg,Vector3(-.148+i*.027,-.011,.075),Vector3(.010,.056,.008),TRIM)
	piece(leg,Vector3(.195,-.048,-.008),Vector3(.08,.142,.126),GLOVE)
	piece(leg,Vector3(.222,-.095,.048),Vector3(.115,.062,.16),ARMOR,true)

	torso=pivot(self)
	piece(torso,Vector3(0.,-.064,-.047),Vector3(.383,.27,.119),SUIT,true)
	piece(torso,Vector3(-.136,-.023,.024),Vector3(.080,.17,.027),ARMOR)
	piece(torso,Vector3(.137,-.023,.024),Vector3(.080,.17,.027),ARMOR)
	for side in [-1.,1.]:
		piece(torso,Vector3(side*.14,.038,.041),Vector3(.075,.022,.013),TRIM)
		piece(torso,Vector3(side*.14,-.041,.041),Vector3(.075,.022,.013),TRIM)

	wound=piece(self,Vector3.ZERO,Vector3(.038,.03,.012),Color("631c27"),true)
	hand=pivot(self)
	piece(hand,Vector3(.086,-.136,-.007),Vector3(.124,.27,.093),SUIT,true).rotation.z=.61
	glove(hand,Vector3(.016,-.038,.008),1.)

	clamp_tool=pivot(hand)
	for side in [-1.,1.]:
		var jaw=pivot(clamp_tool)
		jaw.position.x=side*.009
		piece(jaw,Vector3(0.,.042,.0),Vector3(.008,.098,.011),CLAMP)
		piece(jaw,Vector3(0.,-.013,0.),Vector3(.027,.033,.016),TRIM,true)
		jaws.append(jaw)
	fragment=piece(clamp_tool,Vector3(0.,.087,0.),Vector3(.023,.028,.016),Color("bd956b"),true)

	wrap_roll=pivot(hand)
	piece(wrap_roll,Vector3(0.,.025,.006),Vector3(.067,.065,.061),GAUZE,true)
	piece(wrap_roll,Vector3(0.,.029,.036),Vector3(.021,.020,.009),Color("a98f67"),true)
	for i in 3:
		wraps.append(piece(self,Vector3.ZERO,Vector3(.056,.14,.019),GAUZE,true))
	hide()

func pose(zone: int,phase: float):
	show()
	var fov_scale=tan(deg_to_rad(game.cam.fov)*.5)
	position=Vector3(0.,-.12*fov_scale,-.59)
	scale=Vector3(fov_scale,fov_scale,1.)
	var side=-1. if zone in [3,5] else 1.
	var enter=smoothstep(0.,.085,phase)*(1.-smoothstep(.93,1.,phase))
	var down=Vector3.DOWN*.38*(1.-enter)
	var site=Vector3(side*.045,-.048,.048)
	arm.visible=zone in [2,3]
	leg.visible=zone in [4,5]
	torso.visible=not arm.visible and not leg.visible
	arm.position=down+Vector3(-side*.013,-.047,0.)
	arm.rotation.z=.13*side
	arm.scale.x=side
	leg.position=down+Vector3(0.,-.031,-.009)
	leg.rotation.z=.31*side
	leg.scale.x=side
	torso.position=down+Vector3(0.,-.055,0.)
	if torso.visible:site=Vector3(0.,-.049,.023)
	if leg.visible:site=Vector3(side*.049,-.039,.053)
	site+=down
	wound.position=site
	wound.visible=phase<.68
	var pull=smoothstep(.29,.48,phase)
	var approach=smoothstep(.08,.25,phase)
	var extraction_tip=site+Vector3(.15*(1.-approach)+.17*pull,.036*(1.-approach)+.108*pull,.037+.071*pull)
	clamp_tool.visible=phase<.53
	fragment.visible=phase>=.31 and phase<.53
	for i in jaws.size():
		jaws[i].rotation.z=(1. if i==0 else -1.)*.13*(1.-smoothstep(.23,.33,phase))
	var orbit=clampf((phase-.54)/.35,0.,1.)*TAU*1.4
	wrap_roll.visible=phase>=.53
	if clamp_tool.visible:
		hand.rotation.z=-.71
		hand.position=extraction_tip-Vector3(0.,.084,0.).rotated(Vector3.BACK,hand.rotation.z)
	else:
		hand.rotation.z=.23*sin(orbit)
		hand.position=site+Vector3(.085*cos(orbit),.084*sin(orbit)-.022,.067)
	for i in wraps.size():
		var strip=wraps[i]
		var threshold=.64+i*.075
		strip.visible=phase>=threshold
		strip.position=site+Vector3((i-1)*.027,0.,.017+i*.007)
		if torso.visible:strip.rotation.z=1.08
		else:strip.rotation.z=.16*side

