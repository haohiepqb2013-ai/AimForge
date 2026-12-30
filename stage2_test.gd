extends SceneTree
class Station extends "res://main.gd":
	func smoke():pass

var g
var t

func _initialize():
	if not OS.is_debug_build() or not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	call_deferred("run")

func run():
	g=Station.new()
	root.add_child(g)
	g.set_process(false)
	g.put("Volume",0.)
	g.put("Quality",0)
	g.put("Enemy quality",0)
	g.put("Zone",1)
	g.put("Bots",3)
	g.put("Waves",false)
	g.put("Damage",true)
	var lib=g.maps
	lib.open()
	g.press_lab("Cầu thang")
	var site=lib.check()
	assert(site,lib.report)
	t=site.terrain
	lib.current=site
	g.start(4)
	for i in 140:g._process(.02)
	assert(g.playing and g.squad.units.size()==3)
	check_walk()
	check_clearance()
	check_rays()
	check_bot()
	check_schema(site)
	check_rotations(site)
	check_props(site)
	print("STAGE2_DONE_OK")
	quit()

func place(p):
	g.actions.clear()
	g.reset_motion()
	g.base_pos=p
	g.cam.position=p+Vector3.UP*1.65
	g.cam.rotation=Vector3.ZERO
	g.crouch=0.
	g.jump_y=0.
	g.vy=0.
	g.velocity=Vector3.ZERO
	g.actions[14]=true

func check_walk():
	assert(is_equal_approx(t.ground_y(Vector3(0,.2,6.2)),.18))
	for z in [2.31,2.9,3.49]:assert(is_equal_approx(t.ground_y(Vector3(0,2,z)),1.8))
	place(Vector3(0,0,8))
	for axis in [Vector2.DOWN,Vector2.UP]:
		for i in 160:
			var last=g.base_pos.y
			g.move_player(.02,axis,false,false,0)
			assert(g.jump_y==0. and absf(last-g.base_pos.y)<.07,str([last,g.base_pos]))
			if axis==Vector2.DOWN and g.base_pos.z< -2.:break
			if axis==Vector2.UP and g.base_pos.z>7.:break
		if axis==Vector2.DOWN:
			assert(is_equal_approx(g.base_pos.y,3.6) and t.surface_at(g.base_pos)=="metal",str(g.base_pos))
		else:assert(g.base_pos.z>7.,str(g.base_pos))
	place(Vector3(0,0,6.5))
	g.velocity=Vector3.FORWARD*5.
	for i in 20:g.move_player(.02,Vector2.DOWN,false,true,0)
	assert(g.base_pos.y>.8 and g.travel.remaining>0 and g.jump_y==0.,str(g.base_pos))
	print("STAGE2_SPRINT_SLIDE_LANDING_OK")

func check_clearance():
	var fixture=preload("res://terrain.gd").new()
	for gap in [1.299,1.3,2.199,2.2]:
		fixture.boxes=[AABB(Vector3(-1,gap,-1),Vector3(2,.2,2))]
		assert(fixture.walk_clear(Vector3.ZERO,1.86,.38)==(gap>=1.3))
		assert(fixture.forced_low(Vector3.ZERO)==(gap<2.2))
	assert(t.walk_clear(Vector3.ZERO,1.86,.38) and not t.forced_low(Vector3.ZERO))
	assert(t.walk_clear(Vector3(0,0,2.9),1.86,.38) and t.forced_low(Vector3(0,0,2.9)))
	assert(not t.walk_clear(Vector3(0,0,5),1.24,.38))
	place(Vector3(-9,0,9))
	# Include acceleration from rest before checking the low passage.
	for i in 28:g.move_player(.02,Vector2.DOWN,false,false,0)
	assert(g.base_pos.z<8. and g.crouch>=.62 and g.cue.text=="Trần thấp" and not g.sprinting,str([g.base_pos,g.cue.text,g.sprinting]))
	for i in 255:g.move_player(.02,Vector2.DOWN,false,false,0)
	assert(g.base_pos.z<3. and g.crouch==0. and g.cue.text!="Trần thấp",str(g.base_pos))
	print("STAGE2_HEADROOM_SHIFT_OK")

func check_rays():
	var c=g.course
	assert(not c.blocked(Vector3(-9,1.55,-1),Vector3(-9,1.55,-3)))
	assert(c.blocked(Vector3(-9,1,-1),Vector3(-9,1,-3)))
	assert(c.blocked(Vector3(-7,1.55,-1),Vector3(-7,1.55,-3)))
	var hit=t.surface_hit(Vector3(0,1,6.05),Vector3(0,0,6.05))
	assert(not hit.is_empty() and absf(hit[0].y-.18)<.001,str(hit))
	assert(absf(t.ground_y(Vector3(0,1,6.05))-.27)<.001)
	assert(not c.blocked(Vector3(8,1.64,0),Vector3(8,1.64,2)))
	assert(c.blocked(Vector3(4.5,1.64,0),Vector3(4.5,1.64,2)))
	assert(t.move_feet(Vector3(8,0,0),Vector3(8,0,2),1.86,true).z<1)
	assert(not c.blocked(Vector3(2.5,4.12,-4),Vector3(3.5,4.12,-4)))
	assert(c.blocked(Vector3(2.5,4.61,-4),Vector3(3.5,4.61,-4)))
	assert(t.move_feet(Vector3(2,3.6,-4),Vector3(4,3.6,-4),1.86,true).x<3)
	# The broad phase must preserve the closest hit on long rotated pieces.
	var rng=RandomNumberGenerator.new()
	rng.seed=7419
	for i in 240:
		var from=Vector3(rng.randf_range(-15,15),rng.randf_range(.1,5),16)
		var to=Vector3(rng.randf_range(-15,15),rng.randf_range(.1,5),-16)
		var nearest=INF
		for part in t.geo.targets:
			var contact=part.hit(from,to)
			if not contact.is_empty():nearest=minf(nearest,from.distance_to(contact[0]))
		var fast=t.geo.hit(from,to)
		assert(fast.is_empty()==is_inf(nearest))
		if not fast.is_empty():assert(absf(from.distance_to(fast[0])-nearest)<.001)
	print("STAGE2_TREAD_OPENINGS_BARS_B40_OK")

func check_bot():
	var c=g.squad.units[0]
	c.skill=0
	c.shift=Vector2.ZERO
	c.floor_y=0.
	c.actor.position=Vector3(0,c.LOCK_HEIGHT,8)
	c.set_phase(c.Phase.CLOSE)
	c.tracking=false
	c.field=c.Field.new()
	c.glide=preload("res://stealth.gd").new()
	for dest in [Vector3(0,3.6,-3),Vector3(0,0,8)]:
		c.known=dest+Vector3.UP*1.6
		c.memory=3.
		c.plan(c.pos2(dest))
		assert(not c.route.is_empty())
		for i in 580:
			c.follow(.02)
			c.animate(.02)
			if c.route.is_empty():break
		assert(c.anchor().distance_to(c.pos2(dest))<.17 and absf(c.floor_y-dest.y)<.02,str([c.anchor(),c.floor_y,dest]))
	print("STAGE2_BOT_UP_DOWN_OK")

func check_schema(site):
	for change in [{"steps":1},{"steps":3.5},{"yaw":"90"},{"landing":8},{"open_under":1},{"at":[17,17]},{"railing":"bad"}]:
		var doc=site.doc.duplicate(true)
		doc.stairs[0].merge(change,true)
		assert(not g.maps.parse(JSON.stringify(doc)),str(change))
	for bad in [[0,0,9,1],{},[0,1,-1,1]]:
		var doc=site.doc.duplicate(true)
		doc.obstacles[0].openings=[bad]
		assert(not g.maps.parse(JSON.stringify(doc)))
	print("STAGE2_VALIDATION_OK")

func check_rotations(site):
	var ramp=t.ramps[0]
	var a=ramp.frame*Vector3(0,0,2)
	var b=ramp.frame*Vector3(0,0,-3)
	var end=t.move_feet(a,b,1.86,true)
	assert(end.distance_to(b+Vector3.UP*1.2)<.02,str(end))
	var hit=t.surface_hit(ramp.frame.origin+Vector3.UP*2,ramp.frame.origin)
	assert(absf(hit[0].y-.6)<.001)
	var fixture=preload("res://terrain.gd").new()
	var stair=site.doc.stairs[0].duplicate(true)
	stair.merge({"yaw":90,"at":[0,0],"open_under":false,"railing":"solid"},true)
	assert(fixture.add_feature(site,"stairs",stair)=="")
	fixture.advanced=true
	assert(fixture.move_feet(Vector3(4,0,0),Vector3(-3.5,0,0),1.86,true).y>3.59)
	assert(not fixture.surface_hit(Vector3(0,2.2,0),Vector3(0,2.2,2)).is_empty())
	assert(not fixture.walk_clear(Vector3(-3,0,0),1.86,.38))
	var wall=site.doc.obstacles[0].duplicate(true)
	wall.yaw=37
	var f=Transform3D(Basis(Vector3.UP,deg_to_rad(37)),Vector3(wall.x,0,wall.z))
	assert(fixture.add_feature(site,"obstacles",wall)=="")
	assert(fixture.surface_hit(f*Vector3(0,1.4,1),f*Vector3(0,1.4,-1)).is_empty())
	assert(not fixture.surface_hit(f*Vector3(1.3,1.4,1),f*Vector3(1.3,1.4,-1)).is_empty())
	assert(not fixture.walk_clear(f*Vector3(2,0,0),1.86,.38))
	print("STAGE2_YAW_RAMP_WALL_STAIRS_OK")

func check_props(site):
	var fixture=preload("res://terrain.gd").new()
	for kind in fixture.Props.TYPES:
		var n=fixture.geo.targets.size()
		var error=fixture.add_feature(site,"props",{"kind":kind,"x":0,"z":0,"yaw":18})
		assert(error=="",kind+" "+error)
		assert((kind in fixture.Props.DECOR)==(n==fixture.geo.targets.size()),kind)
	fixture.geo.build(g)
	print("STAGE2_PROPS_OK ",fixture.Props.TYPES.size())
