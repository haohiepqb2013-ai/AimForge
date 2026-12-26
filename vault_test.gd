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
	check_ceiling()
	check_player()
	check_cargo()
	check_bots()
	check_geometry()
	check_props(site)
	check_old_repro()
	check_mantle_exit()
	g.home()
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

const Vault=preload("res://vault.gd")
var jersey=Transform3D(Basis(Vector3.UP,deg_to_rad(34)),Vector3(5.2,0,6))

func space():
	var e=InputEventKey.new()
	e.keycode=g.key(4)
	e.pressed=true
	g._input(e)
	e.pressed=false
	g._input(e)

func check_ceiling():
	for p in [Vector3(-9,0,6),Vector3(0,0,2.9)]:
		place(p)
		g.move_player(.01,Vector2.ZERO,false,false,0)
		assert(g.cue.text=="Trần thấp")
		var high=0.
		for i in 200:
			if i%5==0:space()
			g.move_player(.01,Vector2.ZERO,false,false,0)
			assert(not g.climb and g.cam.position.y>=g.base_pos.y+1.0299)
			assert(g.base_pos.y==0 and g.jump_y>=0 and g.jump_y+t.HEIGHT-g.crouch<=t.ceiling(p)+.001)
			high=maxf(high,g.jump_y)
		assert(high>0.)
		for i in 60:g.move_player(.01,Vector2.ZERO,false,false,0)
		assert(g.jump_y==0.)
		for i in 175:g.move_player(.02,Vector2.RIGHT,false,false,0)
		assert(g.cue.text!="Trần thấp" and g.crouch==0.,str([p,g.base_pos,g.cue.text]))
	print("SPACE_REPEAT_UNDER_STAIRS_AND_DECK_OK")

func check_player():
	for mantle in [false,true]:
		var start=Vector3(-4,0,13.4) if mantle else jersey*Vector3(0,0,1.05)
		place(start)
		if not mantle:g.cam.rotation.y=deg_to_rad(34)
		space()
		assert(g.climb and g.climb.mantle==mantle,str([g.climb,start,g.elapsed]))
		var shots=g.shots
		var end=g.climb.finish
		var expected_frames=ceili(g.climb.duration/.01)
		var frames=0
		while g.climb and frames<=expected_frames+2:
			g.fire()
			g.squad.trigger()
			g.move_player(.01,Vector2.DOWN,false,false,0)
			g.pose_weapon(.01)
			assert(g.shots==shots and g.base_pos.y>=t.ground_y(g.base_pos)-.001)
			assert(g.cam.position.y>=g.base_pos.y+1.0299)
			if frames==21:assert(absf(g.cam.rotation.z)>.05 and g.weapon.rotation.x<-.2)
			frames+=1
		assert(not g.climb and g.base_pos.is_equal_approx(end) and g.jump_y==0. and abs(frames-expected_frames)<=1)
		if mantle:assert(is_equal_approx(end.y,1.1))
		else:assert((jersey.affine_inverse()*end).z<-.7 and end.y==0.)
	print("PLAYER_SPACE_VAULT_MANTLE_NO_FIRE_OK")

func check_bots():
	for lv in [3,4]:
		var c=g.squad.units[lv-3]
		c.skill=lv
		c.floor_y=0.
		c.shift=Vector2.ZERO
		c.actor.position=jersey*Vector3(0,c.LOCK_HEIGHT,1.05)
		c.field=c.Field.new()
		c.glide=preload("res://stealth.gd").new()
		c.visual_jump=0.
		c.vault_check=0.
		c.fight.bot_reload=0.
		c.set_phase(c.Phase.CLOSE)
		c.known=jersey*Vector3(0,1.6,-3)
		c.plan(c.pos2(c.known))
		c.follow(.01)
		assert(c.climb,str([lv,c.route,c.fight.enemy.hp]))
		var n=c.enemy_shots
		for i in 50:
			c.locked_at=1
			c.discharge()
			c.tick(.01)
			c.animate(.01)
			if i==18:assert(c.actor.rotation.x>.4 and c.actor.position.y>2.)
			assert(c.enemy_shots==n)
			if not c.climb:break
		assert(not c.climb and not c.route.is_empty() and (jersey.affine_inverse()*c.actor.position).z<-.7)
		var old=c.anchor()
		c.follow(.08)
		assert(c.anchor().distance_to(old)>.01)
		# The next bot uses the same vault. Vacate its landing before testing it.
		c.actor.position.x+=3.
	print("BOT_LEVEL_4_5_VAULT_ANIMATE_REPLAN_OK")

func check_geometry():
	var world=preload("res://terrain.gd").new()
	var bounds=Rect2(-5,-5,10,10)
	var p=Vector3.ZERO
	var f=Vector3.FORWARD
	for height in [.44,.45,1.55,1.56]:
		world.boxes=[AABB(Vector3(-1,0,-1.5),Vector3(2,height,.8))]
		assert((Vault.try_vault(world,bounds,p,f)!=null)==(height>=.45 and height<=1.55))
	world.boxes[0]=AABB(Vector3(-1,0,-1.7),Vector3(2,1,1))
	var thin=Vault.try_vault(world,bounds,p,f)
	assert(thin and not thin.mantle)
	world.boxes[0]=AABB(Vector3(-1,0,-1.5),Vector3(2,1,.8))
	assert(Vault.try_vault(world,Rect2(-5,-2,10,5),p,f)==null)
	world.boxes.append(AABB(Vector3(-2,2.4,-3),Vector3(4,.2,4)))
	assert(Vault.try_vault(world,bounds,p,f)==null)
	world.boxes[1]=AABB(Vector3(-2,0,-3),Vector3(4,4,1.4))
	assert(Vault.try_vault(world,bounds,p,f)==null)
	var hill=preload("res://heightfield.gd").new()
	assert(hill.parse({"base":0,"cell":.5,"ops":[{"op":"slope","rect":[-4,-4,8,2.5],"y0":0,"y1":3.5,"toward":"n","blend":0}]},bounds)=="")
	world.heightfield=hill
	world.boxes.resize(1)
	assert(Vault.try_vault(world,bounds,p,f)==null)
	print("CLIMB_LIMITS_WALL_CEILING_BOUNDS_SLOPE_OK")

func check_props(site):
	for kind in ["jersey","lowwall","sandbag_line","crate_stack","barrel_cluster","loading_dock"]:
		var world=preload("res://terrain.gd").new()
		assert(world.add_feature(site,"props",{"kind":kind,"x":0,"z":0})=="")
		world.advanced=true
		var p=Vector3(0,0,.65+world.Props.TYPES[kind][2]*.5)
		if kind=="crate_stack":p.x=.68
		if kind=="barrel_cluster":p=Vector3(.63,0,1.2)
		var arc=Vault.try_vault(world,site.bounds,p,Vector3.FORWARD)
		assert(arc,kind)
		assert(arc.mantle==(kind in ["crate_stack","loading_dock"]),kind)
	print("SIX_CLIMBABLE_PROP_SHAPES_OK")

func check_mantle_exit():
	var c=g.squad.units[0]
	c.skill=4
	c.actor.position=Vector3(-4,1.6,13.4)
	c.floor_y=0.
	c.shift=Vector2.ZERO
	c.vault_check=0.
	c.set_phase(c.Phase.CLOSE)
	c.known=Vector3(-4,1.6,9)
	c.plan(c.pos2(c.known))
	var ascended=false
	for i in 180:
		if c.climb:
			c.vault_step(.02)
		else:
			c.vault_check=maxf(0.,c.vault_check-.02)
			c.follow(.02)
		if c.floor_y>1.:ascended=true
		if c.route.is_empty() and not c.climb:break
	assert(ascended and c.floor_y==0. and c.anchor().y<10.,str([c.floor_y,c.anchor(),c.route]))
	print("BOT_MANTLE_DROP_CONTINUE_OK")

func check_old_repro():
	var minimum=INF
	for j in 80:
		place(jersey*Vector3(0,0,.72+j*.025 if j<40 else (j-40)*.09))
		g.cam.rotation.y=deg_to_rad(34) if g.base_pos.x>4 else PI
		# Force the ordinary jump too, so a successful vault cannot mask the bug.
		g.vy=5.6
		for i in 85:
			g.move_player(.01,Vector2.DOWN if i<30 else Vector2.ZERO,false,false,0)
			minimum=minf(minimum,g.cam.position.y-g.base_pos.y)
			assert(g.jump_y>=0 and g.base_pos.y>=t.ground_y(g.base_pos)-.001)
	assert(minimum>=t.EYE_MIN-.001,str(minimum))
	print("JERSEY_6800_FRAMES_OK min_eye_above_base=",minimum)

func check_cargo():
	# Both original AABB styles, yawed cargo, then the step of the loaded pallet.
	var cycles=0
	for box in [[-5,-13,0,1.2,0.],[-4.6,12,0,1.1,0.],[4,12,20,1.12,0.],[-5,2.6,18,1.025,.68]]:
		var yaw=deg_to_rad(box[2])
		var frame=Transform3D(Basis(Vector3.UP,yaw),Vector3(box[0],0,box[1]))
		place(frame*Vector3(box[4],0,1.3))
		g.actions.clear()
		for i in 8:
			g.cam.rotation.y=yaw+PI*(i%2)
			space()
			assert(g.climb and g.climb.mantle,str([box,i,g.base_pos]))
			var steps=ceili(g.climb.duration/.01)+2
			for k in steps:g.move_player(.01,Vector2.ZERO,false,false,0)
			assert(absf(g.base_pos.y-box[3])<.001 and g.jump_y==0.)
			for k in 100:
				g.move_player(.01,Vector2.DOWN,false,false,0)
				assert(t.clear_body(g.base_pos+Vector3.UP*g.jump_y))
				if g.jump_y>0.:break
			for k in 50:g.move_player(.01,Vector2.ZERO,false,false,0)
			assert(g.base_pos.y==0. and g.jump_y==0. and g.fall.tier==0)
			cycles+=1
	print("STAGE2_REPEAT_CARGO_OK ",cycles)
