extends SceneTree
const Vault=preload("res://vault.gd")
const Terrain=preload("res://terrain.gd")
const BOUNDS=Rect2(-8,-8,16,16)

func _initialize():
	if not OS.is_debug_build() or not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	run()
	quit()

func run():
	var count=0
	for angle in [0,18,20,45,83,135,-34]:
		var t=Terrain.new()
		var frame=Transform3D(Basis(Vector3.UP,deg_to_rad(angle)),Vector3.ZERO)
		var size=Vector3(3,1.12,1.1)
		t.advanced=true
		t.geo.cargo(frame,Vector3.UP*.56,size,Color("b17950"),"wood",true)
		assert(t.geo.targets.size()==1)
		for i in 32:
			var dir=Vector3.FORWARD.rotated(Vector3.UP,i*TAU/32.)
			var from=-dir*(minf(1.5/maxf(.001,absf(dir.x)),.55/maxf(.001,absf(dir.z)))+.65)
			var start=frame*from
			if not t.clear_body(start):continue
			var hit=t.surface_hit(start+Vector3.UP*.5,Vector3.UP*.5)
			assert(hit and absf(hit[0].distance_to(start+Vector3.UP*.5)-.65)<.001)
			var arc=Vault.try_vault(t,BOUNDS,start,frame.basis*dir)
			if not arc:continue
			var p=arc.settle(t)
			assert(t.clear_body(p) and absf(p.y-size.y)<.001)
			var state=[p,0.,0.,0.]
			for j in 90:
				state=t.advance(state[0],state[1],state[2],0.,state[0]+frame.basis*dir*.05,.02)
				assert(t.clear_body(state[0]+Vector3.UP*state[1]))
			assert(state[0].y==0 and state[1]==0 and state[0].distance_to(p)>3.)
			count+=1
		var q=t.separate(frame*Vector3(1.75,0,.8))
		assert(q!=null and t.clear_body(q))
	assert(count>=112)
	print("CARGO_RAY_MANTLE_EXIT_OK ",count)
	var world=Terrain.new()
	world.boxes=[AABB(Vector3(-2,0,-1.45),Vector3(4,1,.8)),AABB(Vector3(-2,0,-3),Vector3(4,3,.95))]
	assert(not Vault.try_vault(world,BOUNDS,Vector3.ZERO,Vector3.FORWARD))
	print("CARGO_NARROW_GAP_REJECTED_OK")
