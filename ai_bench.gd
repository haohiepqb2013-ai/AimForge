extends SceneTree
# Copy this file unchanged to the reference tree to compare the two versions.
class Station extends "res://main.gd":
	func smoke():pass

const DT=.02
const TRIALS=24
const RUNS=8
var g

func _initialize():
	if not OS.is_debug_build() or not OS.get_cmdline_user_args().has("--test"):
		quit(2)
		return
	call_deferred("run")

func prepare(level,i):
	g.put("Bot level",level-1)
	g.start(4)
	g.entry_pose(1.)
	g.elapsed=1.
	g.clock=60.
	var c=g.course
	c.solids=[]
	c.nav.fill_solid_region(c.nav.region,false)
	c.set_phase(c.Phase.AIM)
	c.corner=false
	c.shift=Vector2.ZERO
	c.actor.position=Vector3(0,1.6,2.-[6.,12.,20.][i%3])
	c.actor.rotation=Vector3.ZERO
	c.known=c.actor.position+Vector3.FORWARD
	c.animate(.02)
	c.actor.rotation=Vector3.ZERO
	c.load_pose=0.
	seed(228001+i)
	return c

func run():
	g=Station.new()
	root.add_child(g)
	g.set_process(false)
	var options={"Quality":0,"Enemy quality":0,"Waves":false,"Bot ms":200,"Volume":0.,"Zone":1,"Damage":true,"Weapon":2,"Bots":1,"Scene":0}
	for k in options:g.put(k,options[k])
	for level in [2,3,4,5]:
		var first_ms=0
		var opportunities=0
		var first_hits=0
		var shots=0
		var hits=0
		var damage=0
		var early=0
		var turns=0
		var slides=0
		var moving=0
		for i in TRIALS+RUNS:
			var c=prepare(level,i)
			var mobility=i>=TRIALS
			if mobility:c.fight.player.hp=10000
			var last_side=0
			var sliding=false
			# Count a reversal only after travelling 32 cm from a running extremum.
			var extreme=c.anchor().x
			for j in (150 if mobility else 60):
				var t=j*DT
				g.base_pos.x=1.65*sin(2.25*t+i*.7)
				g.cam.position=g.base_pos+Vector3.UP*1.65
				if mobility and j in [19,72,123]:
					var pass_point=c.actor.position+Vector3(.65,-.3,0)
					g.squad.noise("shot",g.cam.position)
					g.squad.check_pass(g.cam.position,g.cam.position.direction_to(pass_point),INF)
				var before=c.enemy_shots
				var hp=c.fight.player.hp
				c.tick(DT,1000000+j*20000)
				c.animate(DT)
				if not mobility and c.enemy_shots>before:
					shots+=1
					if hp>c.fight.player.hp:hits+=1
					if before==0:
						opportunities+=1
						first_ms+=20*j
						if hp>c.fight.player.hp:first_hits+=1
				if not mobility and j<25:early+=hp-c.fight.player.hp
				if mobility:
					var x=c.anchor().x
					var offset=x-extreme
					if last_side!=0 and offset*last_side>0:
						extreme=x
					elif absf(offset)>.32:
						if last_side!=0:turns+=1
						last_side=signf(offset)
						extreme=x
					if c.walking:moving+=1
					if not sliding and c.glide.remaining>0:slides+=1
					sliding=c.glide.remaining>0
				if c.fight.player.hp<=0:break
			if not mobility:damage+=100-c.fight.player.hp
			if i%4==3:await process_frame
		print("BENCH Lv%d first_ms=%.2f fired=%d first_hits=%d hits=%d shots=%d hp=%.2f early=%.2f turns=%d slides=%d moving=%d"%[level,float(first_ms)/maxi(1,opportunities),opportunities,first_hits,hits,shots,float(damage)/TRIALS,float(early)/TRIALS,turns,slides,moving])
	# Real spawn, cover, and door sequence. Stationary target signals its area
	# by making a shot noise every 1.5 s. No simulated return damage.
	var dealt=0
	var kills=0
	var contacts=0
	for i in 8:
		seed(33801+i)
		g.put("Scene",i%4)
		g.start(4)
		g.entry_pose(1.)
		g.elapsed=1.
		var c=g.course
		var seen=false
		for j in 600:
			if j%75==50:g.squad.noise("shot",g.cam.position)
			c.tick(DT,1000000+j*20000)
			c.animate(DT)
			if c.tracking:seen=true
			if c.fight.player.hp<=0:break
		dealt+=100-c.fight.player.hp
		if seen:contacts+=1
		if c.fight.player.hp<=0:kills+=1
		print("MAP run=",i," gate=",c.door," hp=",c.fight.player.hp," shots=",c.enemy_shots," phase=",c.phase," pos=",c.actor.position)
		await process_frame
	print("BENCH maps Lv5 contacts=",contacts," kills=",kills," damage=",dealt," mean=",dealt/8.)
	print("BENCHMARK_OK")
	await g.close_cleanly()
