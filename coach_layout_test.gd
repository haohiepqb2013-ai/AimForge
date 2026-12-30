extends SceneTree
class Station extends "res://main.gd":
	func smoke():pass
var g
var issues=0
func _initialize():
	if not OS.is_debug_build() or not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	call_deferred("run")

func check(id,capture=false):
	await process_frame
	await process_frame
	var boxes=[]
	for n in g.ui.get_children():
		if not (n is Label or n is Button) or not n.is_visible_in_tree() or n.text=="":continue
		var b=n.get_global_rect()
		if b.position.y<80:continue
		if b.end.x>1281 or b.end.y>720:
			print("OUT ",id," ",n.text," ",b)
			issues+=1
		for pair in boxes:
			if b.intersection(pair[0]).get_area()>4:
				print("OVERLAP ",id," ",n.text," ",pair[1]," ",b," ",pair[0])
				issues+=1
		boxes.append([b,n.text])
	if capture and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		print("IMAGE ",id," ",img.get_size())
		assert(img.get_size()==root.size and root.size in [Vector2i(1280,720),Vector2i(1920,1080)])
		assert(img.save_png("res://"+id+str(root.size.x)+".png")==OK)
	print("VIEW ",id," ",root.size," ",boxes.size())

func run():
	if DisplayServer.get_name()!="headless" and root.size.x>=1920:
		root.borderless=true
		root.size=Vector2i(1920,1080)
		await process_frame
		await process_frame
	g=Station.new()
	root.add_child(g)
	g.set_process(false)
	g.put("Quality",1)
	g.put("Enemy quality",1)
	g.put("Volume",0.)
	g.put("Game",0)
	var t=g.training
	var day=t.today()
	var m=t.Planner
	var monday=m.week(day)*7-3
	var rows=[]
	for j in [0,1,3,4,6,7]:
		for i in 3+j:
			rows.append({"date":Time.get_date_string_from_unix_time((monday-7*j)*86400),"profile":0,"level":3,"data":{"ok":i>j/2 and j!=4}})
	g.cfg.set_value("peek_school","history",rows)
	var points=m.aggregate(m.observations(g.cfg,0,day),day)
	assert(not points.has(["peek",2]) and points[["peek",4]]==[0.,7] and points[["peek",0]][1]==3)
	assert(m.aggregate(m.observations(g.cfg,1,day),day).is_empty())
	g.cfg.set_value("coach","custom",{"bots":1,"level":2,"gun":1,"name":"Kèo của tôi"})
	var tmp=ConfigFile.new()
	assert(tmp.parse(g.cfg.encode_to_text())==OK)
	var many=[]
	many.resize(160)
	many.fill(100.)
	m.record(tmp,0,day,"peek",many)
	tmp.set_value("peek_school","history",[])
	var saved=ConfigFile.new()
	assert(saved.parse(tmp.encode_to_text())==OK)
	assert(m.chart(saved,0,day)[["peek",0]]==[16200.,163])
	assert(m.chart(saved,1,day).is_empty())
	t.rebuild(30)
	t.plan().index=2
	t.rest_until=Time.get_ticks_msec()+15000
	t.screen()
	await check("coach",true)
	for key in t.Dashboard.KEYS:
		t.pick_skill(key)
		await check(key,key=="react")
	t.detail()
	await check("skills",true)
	t.rebuild(8)
	t.outline()
	await check("plan",true)
	for i in 7:
		t.academy.menu(i)
		await check("academy"+str(i),i==0)
	for style in range(1,8):
		g.put("Interface style",style)
		t.pick_skill("peek")
		await check("theme"+str(style),style==1)
	print("COACH_LAYOUT_END issues=",issues)
	assert(issues==0)
	g.home()
	await g.close_cleanly()
