extends "res://group_ui_test.gd"

func key(g,k):
	var e=InputEventKey.new()
	e.keycode=k
	e.pressed=true
	g._input(e)

func run():
	port=49852
	var h=add()
	var g=h.g
	var chat=h.chat
	g.start(4)
	key(g,KEY_ENTER)
	assert(chat.typing)
	key(g,KEY_W)
	key(g,KEY_ESCAPE)
	assert(not chat.typing and not g.pause_game.frozen and g.actions.is_empty())
	chat.submit("@An giữ góc trái")
	assert(chat.history.size()==2)
	var bot=g.squad.units[0]
	bot.phase=bot.Phase.CLOSE
	bot.fight.enemy.hp=90
	chat.answer("@An giữ góc trái")
	assert(chat.history.back().begins_with("Bot An#1:"))
	chat.answer("@Sai test")
	assert(chat.history.back().contains("Không tìm thấy"))
	bot.fight.enemy.hp=0
	chat.answer("@An#1 chào")
	assert(chat.history.back().contains("đã bị hạ"))
	chat.publish("Bạn","đm")
	assert(chat.history.back().contains("***"))
	print("OFF ",chat.history)
	g.home()
	connect_test(h,true)
	for i in 4:
		connect_test(add())
		pump(10)
	assert(h.members.size()==5 and chat.history.is_empty())
	for s in stations:s.room.chat.submit("Chào [b]bạn[/b] "+str(s.room.uid))
	pump()
	assert(chat.history.size()==5)
	for s in stations:assert(s.room.chat.history==chat.history)
	chat.submit("Chào [b]bạn[/b] 1")
	chat.receive(["chat_line",1,"Fake","x"])
	chat.accept(1,"x".repeat(181))
	assert(chat.history.size()==5)
	print("FIVE_OK ",chat.history)
	g.choose("Zone",1)
	pump(10)
	h.request_start()
	pump(145)
	assert(h.game)
	g.pause_game.change(true)
	pump()
	var a=stations[1].room
	var elapsed=h.game.elapsed
	a.chat.submit("@An giữ góc trái")
	pump()
	assert(chat.history.size()==7 and elapsed==h.game.elapsed)
	for s in stations:assert(s.room.chat.history==chat.history)
	print("PAUSE ",chat.history.back())
	h.g.pause_game.change(false)
	pump()
	h.finish("test")
	pump()
	h.select_map(1,3)
	pump(12)
	h.request_start()
	pump(200)
	assert(g.squad and not g.squad.units.is_empty())
	var enemy=g.squad.units[0]
	enemy.phase=enemy.Phase.CLOSE
	enemy.fight.enemy.hp=85
	a.chat.submit("@An chào")
	pump()
	print(chat.history.back())
	assert(chat.history.back().begins_with("Bot An#1:"))
	for s in stations:assert(s.room.chat.history==chat.history)
	a.close()
	assert(a.chat.history.is_empty())
	for s in stations:s.room.close()
	print("CHAT5_OK")
	quit()
