extends "res://group_ui_test.gd"
func run():
	var n=5 if OS.get_cmdline_user_args().has("--five") else 2
	port=49780+n
	var h=add()
	connect_test(h,true)
	for i in n-1:
		connect_test(add())
		pump(8)
	h.stages(true)
	pump(160)
	h.dismiss()
	h.request_start()
	pump(200)
	for s in stations:
		assert(s.room.game and s.room.game.units.size()==n)
		s.room.net_trace.begin(s.room)
		s.actions[0]=true
	for j in 4:
		pump(30)
		for s in stations:
			s.actions.clear()
			s.actions[2 if j%2==0 else 3]=true
	for s in stations:
		s.room.net_trace.stop()
		s.room.close()
	print("NET7_OK ",n)
	quit()
