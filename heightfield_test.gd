extends SceneTree
class Station extends "res://main.gd":
	func smoke():pass

var g
var t
var field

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
	g.put("Quality",1)
	g.put("Enemy quality",0)
	g.put("Zone",1)
	g.put("Bots",3)
	g.put("Waves",false)
	g.put("Damage",true)
	var lib=g.maps
	for name in ["harbor","garage"]:
		lib.current=lib.parse(lib.read("res://examples/"+name+".json"))
		assert(lib.current and (not lib.current.terrain or not lib.current.terrain.heightfield))
		g.start(4)
		for i in 120:g._process(.02)
		assert(g.playing and g.base_pos.y==0. and g.squad.units.size()==3)
		g.home()
		await process_frame
	print("HEIGHTFIELD_LEGACY_DUEL_OK")
	lib.open()
	g.press_lab("Đồi thử")
	var site=lib.check()
	assert(site,lib.report)
	t=site.terrain
	field=t.heightfield
	assert(field.cols==33 and field.rows==41 and field.origin==Vector2(-16,-20))
	assert(is_equal_approx(site.spawn.y,.6) and site.opposing_gates().size()==3)
	assert(is_equal_approx(field.ground_y(-13,0),2.8))
	assert(is_equal_approx(field.ground_y(-13,10),1.7))
	assert(is_equal_approx(field.ground_y(12,0),-1.4))
	assert(is_equal_approx(field.ground_y(0,0),4.2))
	check_schema(site)
	check_edges(site)
	lib.current=site
	g.start(4)
	assert(g.entrance and not g.entrance.temporary)
	assert(g.radio.speaker.position==Vector3(12,-.65,5))
	var count=0
	for n in g.arena.get_children():
		if n.name.begins_with("Soil_"):count+=1
	assert(count==6)
	for i in 160:
		g._process(.02)
		if g.entrance:assert(absf(g.cam.position.y-t.soil(g.cam.position)-1.65)<.04)
	for c in g.squad.units:
		assert(absf(c.floor_y-t.soil(c.actor.position))<.1)
		assert(is_equal_approx(c.doors[c.door].position.y,c.gate_y()+2.98*c.door_progress) or c.phase!=c.Phase.OPEN)
	assert(is_equal_approx(g.course.doors[4].position.y,.6))
	print("HEIGHTFIELD_CHUNKS_GATES_SPEAKER_OK")
	check_rays()
	# Remove the ray target from the walking lane, even if check_rays failed.
	g.squad.units[0].actor.position=Vector3(-8,2.25,-12)
	check_walk()
	check_bot()
	check_layers()
	print("HEIGHTFIELD_DONE_OK")
	quit()

func check_schema(site):
	var test=preload("res://heightfield.gd").new()
	assert(test.parse({},Rect2(0,0,0,2))!="")
	assert(test.parse({},Rect2(0,0,2,0))!="")
	assert(test.parse({"cell":8},Rect2(-2,-3,6,6))=="")
	assert(test.cols==2 and test.rows==2)
	assert(test.ray(Vector3(5,1,0),Vector3(5,-1,0))<0.)
	assert(test.ray(Vector3(0,1,0),Vector3(0,-1,0))==.5)
	for bad in [null,[],{"cell":0},{"ops":[{"op":"stairs"}]},{"ops":[{"op":"ditch","path":[]}]}]:
		var doc=site.doc.duplicate(true)
		doc.terrain=bad
		assert(not g.maps.parse(JSON.stringify(doc)))
	var data=site.doc.duplicate(true)
	data.speaker=[12,0]
	data.surfaces=[]
	for material in ["concrete","asphalt","mud","dirt","wood","metal"]:
		data.surfaces.append([0,0,1,1,material])
	var resolved=g.maps.parse(JSON.stringify(data))
	assert(resolved and is_equal_approx(resolved.doc.speaker[1],3.2))
	assert(resolved.surfaces[0][1]=="stone" and resolved.surfaces[2][1]=="grass")
	data.stairs=[]
	assert(g.maps.parse(JSON.stringify(data)))
	data.stairs=[{}]
	assert(not g.maps.parse(JSON.stringify(data)))
	print("HEIGHTFIELD_SCHEMA_SURFACES_OK")

func check_rays():
	var a=Vector3(0,2.25,12)
	var b=Vector3(0,2.25,-12)
	var fraction=field.ray(a,b)
	assert(fraction>0. and fraction<.5)
	var p=a.lerp(b,fraction)
	assert(absf(t.soil(p)-p.y)<.0001)
	var c=g.squad.units[0]
	assert(c.blocked(a,b) and c.blocked(b,a) and not c.blocked(a+Vector3.UP*3,b+Vector3.UP*3))
	c.set_phase(c.Phase.AIM)
	c.actor.position=b
	c.floor_y=.6
	g.cam.position=a
	g.fire_dir=Vector3.FORWARD
	c.impact(a,g.fire_dir,-1)
	assert(absf(c.shot_stop-a.distance_to(p))<.001)
	# The first ballistic chord is not horizontal even with zero wind.
	var end=g.Flight.point(a,g.fire_dir,g.active_weapon,g.Flight.STEP)
	var f=field.ray(a,end,false)
	assert(f>0. and f<1.)
	c.shot_stop=INF
	c.impact()
	assert(absf(c.shot_stop-f*g.Flight.STEP)<.001)
	assert(absf(t.soil(a.lerp(end,f))-a.lerp(end,f).y)<.0001)
	assert(c.fight.ray(c,false,a,g.fire_dir)[0]==-1)
	assert(c.fight.ray(c,false,b+Vector3.BACK*2,g.fire_dir)[0]>=0)
	g.cam.position=Vector3(12,1,0)
	g.fire_dir=Vector3.DOWN
	c.impact()
	assert(absf(c.shot_stop-2.4)<.001)
	assert(not c.blocked(Vector3(12,-.4,3),Vector3(12,-.4,-3)))
	print("HEIGHTFIELD_BALLISTICS_OK ",p)

func check_walk():
	g.put("Motion",true)
	g.actions[14]=true
	g.cam.rotation=Vector3.ZERO
	for x in [0.,12.]:
		g.base_pos=Vector3(x,.6,16)
		var extreme=.6
		for i in 335:
			var phase=g.run_phase
			g.move_player(.02,Vector2.DOWN,false,false,0)
			assert(g.jump_y==0. and absf(g.base_pos.y-t.soil(g.base_pos))<.001)
			var dip=.012*(1.-cos(phase*2.))
			assert(absf(g.cam.position.y-g.base_pos.y-1.65+dip)<.001,str([i,g.base_pos,g.cam.position,dip]))
			extreme=maxf(extreme,g.base_pos.y) if x==0. else minf(extreme,g.base_pos.y)
		if x==0.:
			assert(g.base_pos.z< -15. and extreme>4.15,str([g.base_pos,extreme]))
		else:
			# The trench ends in a barricade at z=-6. Reverse to climb out.
			assert(g.base_pos.z< -4.9 and g.base_pos.z> -5.2 and extreme< -1.39,str([g.base_pos,extreme]))
			for i in 220:
				g.move_player(.02,Vector2.UP,false,false,0)
				assert(g.jump_y==0. and absf(g.base_pos.y-t.soil(g.base_pos))<.001)
			assert(g.base_pos.z>15. and is_equal_approx(g.base_pos.y,.6))
	g.actions.clear()
	var a=Vector3(.1,0,4.6)
	a.y=t.soil(a)
	var b=Vector3(.2,0,5.)
	b.y=t.soil(b)
	for i in 6:g.casings.drop(a)
	g.casings.tick(.02)
	assert(g.casings.crossed(0,a,b,true))
	print("HEIGHTFIELD_RUN_CASINGS_OK")

func check_bot():
	var c=g.squad.units[0]
	c.skill=0
	c.shift=Vector2.ZERO
	c.floor_y=.6
	c.actor.position=Vector3(0,.6+c.LOCK_HEIGHT,-12)
	c.set_phase(c.Phase.CLOSE)
	c.tracking=false
	c.field=c.Field.new()
	c.glide=preload("res://stealth.gd").new()
	var dest=Vector3(0,4.2,0)
	c.known=dest+Vector3.UP*1.6
	c.memory=3.
	c.plan(c.pos2(dest))
	assert(not c.route.is_empty())
	for i in 560:
		c.follow(.02)
		c.animate(.02)
		var feet=c.anchor()
		assert(absf(c.floor_y-field.ground_y(feet.x,feet.y))<.005)
		if c.route.is_empty():break
	assert(c.anchor().length()<.15 and absf(c.floor_y-4.2)<.02)
	print("HEIGHTFIELD_BOT_ASCENT_OK")

func check_layers():
	var doc=JSON.parse_string(g.maps.read("res://examples/garage.json"))
	doc.terrain={"base":0.,"ops":[{"op":"hill","at":[0,0],"h":.45,"r":3}]}
	var map=g.maps.parse(JSON.stringify(doc))
	assert(map,g.maps.report)
	assert(is_equal_approx(map.terrain.ground_y(Vector3.ZERO),.45))
	assert(is_equal_approx(map.terrain.ground_y(Vector3(0,3.6,0)),3.6))
	assert(is_equal_approx(map.terrain.ground_y(Vector3(-5,1.8,8.5)),1.8))
	assert(not map.terrain.path(Vector3(-5,0,15),Vector3(-5,3.6,2)).is_empty())
	print("HEIGHTFIELD_DECK_RAMP_OK")

func check_edges(site):
	var doc=site.doc.duplicate(true)
	doc.terrain={"cell":.75,"base":0.,"ops":[{"op":"slope","rect":[-16,-20,32,40],"y0":-1.,"y1":3.,"toward":"e"}]}
	doc.speaker=[0,5,0]
	doc.props=[{"kind":"jersey","x":0,"z":0,"yaw":34}]
	var hill=g.maps.parse(JSON.stringify(doc))
	assert(hill,g.maps.report)
	var hf=hill.terrain.heightfield
	for gate in hill.gates:
		for offset in [-1.69,0.,1.69]:
			for depth in [0.,.4,.68,.96,1.5]:
				var p=gate.point+gate.direction.orthogonal()*offset+gate.direction*depth
				assert(absf(hf.ground_y(p.x,p.y)-gate.y)<.0001)
		assert(is_equal_approx(gate.y,gate.entry_y))
	for box in hill.solids:
		for i in 8:
			var v=box.get_endpoint(i)
			assert(box.position.y<hf.ground_y(v.x,v.z))
	var grounded=false
	for part in hill.terrain.geo.nearby(Vector3.ZERO):
		if not part.contains(Vector3.ZERO):continue
		grounded=true
		for i in 8:
			var v=part.frame*part.local.get_endpoint(i)
			assert(part.bounds.position.y<hf.ground_y(v.x,v.z))
	assert(grounded)
	var vertices=hf.apron_mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var rim={}
	for v in vertices:
		assert(not hill.bounds.grow(-.001).has_point(Vector2(v.x,v.z)))
		rim[v]=true
	for j in hf.rows:
		for i in hf.cols:
			if i not in [0,hf.cols-1] and j not in [0,hf.rows-1]:continue
			var q=hf.origin+Vector2(i,j)*hf.cell
			assert(rim.has(Vector3(q.x,hf.at(i,j),q.y)))
	print("HILL_SLOPED_GATES_FOUNDATIONS_PARTIAL_GRID_OK")
