extends "res://online_test.gd"

# Exercise actual client and host first-person paths with independent loadouts.
func run():
	port=31838
	var host=add()
	var guest=add()
	host.g.put("Quality",3)
	guest.g.put("Quality",1)
	connect_test(host,true)
	connect_test(guest)
	pump()
	host.select_trial(host.g.mission.stages.size())
	pump()
	guest.ready_up()
	pump()
	host.launch()
	pump(230)
	for r in [host,guest]:
		var g=r.g
		assert(r.game and r.game.me and r.coop)
		for optic in range(7):
			for id in range(6):
				g.cfg.set_value("attachments",str(id),Vector3i(optic,2,1))
				r.game.me.gun=id
				r.game.me.parts=Vector3i(optic,2,1)
				r.game.workshop.cached[id]=r.game.me.parts
				g.actions[10]=true
				g.locked[10]=true
				for f in 20:r.game.first_person(.02)
				assert(g.gear.parts==Vector3i(optic,2,1))
				assert(g.ads==1. and g.weapon.visible)
				if id>0:
					var mat=g.gear.receiver_material
					assert(mat and mat==g.rig.material_override)
					assert(mat.get_shader_parameter("ads_stock_offset").is_equal_approx(g.gear.ADS_STOCK_POSES[id]))
					for child in g.rig.get_children():
						if child.name in ["ReceiverTrim","ReceiverHardware"]:assert(child.material_override==mat)
				g.actions[10]=false
				g.locked[10]=false
				for f in 20:r.game.first_person(.02)
				assert(g.ads==0.)
				if id>0:assert(g.gear.receiver_material.get_shader_parameter("ads_stock_offset")==Vector2.ZERO)
		print("COOP_ADS_42_OK host=",r.host)
	quit()
